package com.fuse.websocket;

import android.util.Base64;

import java.io.BufferedInputStream;
import java.io.DataInputStream;
import java.io.EOFException;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.net.URI;
import java.nio.charset.Charset;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;

import javax.net.ssl.HttpsURLConnection;
import javax.net.ssl.SSLParameters;
import javax.net.ssl.SSLSocket;
import javax.net.ssl.SSLSocketFactory;

/**
 * A WebSocket client (RFC 6455) built only on the platform's java.net and
 * javax.net.ssl APIs, since Android has no public WebSocket client of its own.
 *
 * Events follow the same contract as the iOS implementation:
 *   onOpen  - once, when the handshake completes
 *   onError - at most once, for a failure; followed by onClose
 *   onClose - once, when the connection ends for any reason
 *
 * Events and received messages are delivered on a background thread.
 */
public final class WebSocket {

	public interface Listener {
		void onOpen();
		void onClose();
		void onError(String message);
		void onText(String text);
		void onBinary(byte[] data);
	}

	static final Charset UTF8 = Charset.forName("UTF-8");
	static final String GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
	static final int CONNECT_TIMEOUT_MS = 30000;
	static final int CLOSE_TIMEOUT_MS = 5000;

	static final int OP_CONTINUATION = 0x0;
	static final int OP_TEXT = 0x1;
	static final int OP_BINARY = 0x2;
	static final int OP_CLOSE = 0x8;
	static final int OP_PING = 0x9;
	static final int OP_PONG = 0xA;

	static final int CONNECTING = 0, OPEN = 1, CLOSING = 2, CLOSED = 3;

	final URI _uri;
	final String[] _protocols;
	final SecureRandom _random = new SecureRandom();

	volatile Listener _listener;
	ExecutorService _writer;
	ScheduledExecutorService _timer;
	Socket _socket;
	OutputStream _output;

	int _state = CLOSED;
	boolean _started;
	boolean _errored;
	boolean _closeSent;

	public WebSocket(String url, String[] protocols, Listener listener) {
		URI uri;
		try {
			uri = new URI(url);
		} catch (Exception e) {
			uri = null;
		}
		_uri = uri;
		_protocols = protocols != null ? protocols : new String[0];
		_listener = listener;
	}

	/** Opens the connection. Does nothing if already open or connecting. */
	public synchronized void connect() {
		if (_state != CLOSED)
			return;
		_state = CONNECTING;
		_started = true;
		_errored = false;
		_closeSent = false;
		_writer = Executors.newSingleThreadExecutor();
		_timer = Executors.newSingleThreadScheduledExecutor();
		// The handshake runs on the writer thread, so anything sent while
		// connecting goes out after it, in order.
		_writer.execute(new Runnable() {
			public void run() { handshake(); }
		});
	}

	public void send(String text) {
		enqueue(OP_TEXT, text.getBytes(UTF8));
	}

	public void send(byte[] data) {
		enqueue(OP_BINARY, data);
	}

	/** Starts the closing handshake with code 1000 (normal closure). */
	public void close() {
		boolean connecting;
		synchronized (this) {
			connecting = _state == CONNECTING;
			if (!connecting) {
				if (_state != OPEN)
					return;
				_state = CLOSING;
			}
		}
		if (connecting) {
			shutdown();
			return;
		}
		try {
			_writer.execute(new Runnable() {
				public void run() { sendClose(1000); }
			});
			// If the server never answers, end it anyway.
			_timer.schedule(new Runnable() {
				public void run() { shutdown(); }
			}, CLOSE_TIMEOUT_MS, TimeUnit.MILLISECONDS);
		} catch (Exception e) {
			shutdown();
		}
	}

	/** Tears down the connection without delivering any more events. */
	public void dispose() {
		_listener = null;
		shutdown();
	}

	// Connecting

	void handshake() {
		try {
			if (_uri == null || _uri.getHost() == null)
				throw new IOException("Invalid WebSocket URL");

			String scheme = _uri.getScheme() != null ? _uri.getScheme().toLowerCase(Locale.US) : "";
			boolean secure;
			if (scheme.equals("wss") || scheme.equals("https"))
				secure = true;
			else if (scheme.equals("ws") || scheme.equals("http"))
				secure = false;
			else
				throw new IOException("Unsupported WebSocket URL scheme '" + scheme + "'");

			String host = _uri.getHost();
			int port = _uri.getPort() != -1 ? _uri.getPort() : secure ? 443 : 80;

			Socket socket = new Socket();
			synchronized (this) {
				if (_state != CONNECTING) {
					socket.close();
					return;
				}
				_socket = socket;
			}
			socket.connect(new InetSocketAddress(host, port), CONNECT_TIMEOUT_MS);
			socket.setTcpNoDelay(true);

			if (secure) {
				SSLSocketFactory factory = (SSLSocketFactory) SSLSocketFactory.getDefault();
				SSLSocket ssl = (SSLSocket) factory.createSocket(socket, host, port, true);
				synchronized (this) { _socket = ssl; }
				// A raw SSLSocket checks the certificate chain but not the host
				// name. Have TLS check it (API 24+), else check it afterwards.
				boolean checksHost;
				try {
					SSLParameters parameters = ssl.getSSLParameters();
					parameters.setEndpointIdentificationAlgorithm("HTTPS");
					ssl.setSSLParameters(parameters);
					checksHost = true;
				} catch (NoSuchMethodError e) {
					checksHost = false;
				}
				ssl.startHandshake();
				if (!checksHost && !HttpsURLConnection.getDefaultHostnameVerifier().verify(host, ssl.getSession()))
					throw new IOException("The certificate for " + host + " does not match the host name");
				socket = ssl;
			}

			byte[] keyBytes = new byte[16];
			_random.nextBytes(keyBytes);
			String key = Base64.encodeToString(keyBytes, Base64.NO_WRAP);

			String path = _uri.getRawPath();
			if (path == null || path.length() == 0)
				path = "/";
			if (_uri.getRawQuery() != null)
				path += "?" + _uri.getRawQuery();

			boolean defaultPort = _uri.getPort() == -1 || port == (secure ? 443 : 80);
			String hostHeader = (host.indexOf(':') >= 0 ? "[" + host + "]" : host)
				+ (defaultPort ? "" : ":" + port);

			StringBuilder request = new StringBuilder()
				.append("GET ").append(path).append(" HTTP/1.1\r\n")
				.append("Host: ").append(hostHeader).append("\r\n")
				.append("Upgrade: websocket\r\n")
				.append("Connection: Upgrade\r\n")
				.append("Sec-WebSocket-Key: ").append(key).append("\r\n")
				.append("Sec-WebSocket-Version: 13\r\n");
			if (_protocols.length > 0) {
				request.append("Sec-WebSocket-Protocol: ");
				for (int i = 0; i < _protocols.length; i++)
					request.append(i > 0 ? ", " : "").append(_protocols[i]);
				request.append("\r\n");
			}
			request.append("\r\n");

			OutputStream output = socket.getOutputStream();
			output.write(request.toString().getBytes(UTF8));
			output.flush();

			DataInputStream input = new DataInputStream(new BufferedInputStream(socket.getInputStream()));
			checkResponse(readHead(input), key);

			synchronized (this) {
				if (_state != CONNECTING)
					return;
				_output = output;
				_state = OPEN;
			}
			socket.setSoTimeout(0);

			Listener listener = _listener;
			if (listener != null)
				listener.onOpen();

			final DataInputStream in = input;
			Thread reader = new Thread(new Runnable() {
				public void run() { read(in); }
			}, "WebSocket reader");
			reader.setDaemon(true);
			reader.start();
		} catch (Exception e) {
			fail(e);
		}
	}

	static String readHead(InputStream input) throws IOException {
		StringBuilder head = new StringBuilder();
		while (head.length() < 4 || !head.substring(head.length() - 4).equals("\r\n\r\n")) {
			int c = input.read();
			if (c == -1)
				throw new EOFException("The server closed the connection during the handshake");
			if (head.length() > 16384)
				throw new IOException("The handshake response is too large");
			head.append((char) c);
		}
		return head.toString();
	}

	void checkResponse(String head, String key) throws Exception {
		String[] lines = head.split("\r\n");
		String[] status = lines[0].split(" ", 3);
		if (status.length < 2 || !status[1].equals("101"))
			throw new IOException("The server refused the WebSocket connection: " + lines[0]);

		String upgrade = null, connection = null, accept = null, protocol = null;
		for (int i = 1; i < lines.length; i++) {
			int colon = lines[i].indexOf(':');
			if (colon <= 0)
				continue;
			String name = lines[i].substring(0, colon).trim().toLowerCase(Locale.US);
			String value = lines[i].substring(colon + 1).trim();
			if (name.equals("upgrade")) upgrade = value;
			else if (name.equals("connection")) connection = value;
			else if (name.equals("sec-websocket-accept")) accept = value;
			else if (name.equals("sec-websocket-protocol")) protocol = value;
		}

		if (upgrade == null || !upgrade.equalsIgnoreCase("websocket"))
			throw new IOException("The server did not upgrade to WebSocket");
		if (connection == null || !connection.toLowerCase(Locale.US).contains("upgrade"))
			throw new IOException("The server did not upgrade the connection");

		MessageDigest sha1 = MessageDigest.getInstance("SHA-1");
		String expected = Base64.encodeToString(sha1.digest((key + GUID).getBytes(UTF8)), Base64.NO_WRAP);
		if (!expected.equals(accept))
			throw new IOException("The server's Sec-WebSocket-Accept is wrong");

		if (protocol != null) {
			boolean requested = false;
			for (String p : _protocols)
				requested |= p.equals(protocol);
			if (!requested)
				throw new IOException("The server chose a protocol that was not requested: " + protocol);
		}
	}

	// Receiving

	void read(DataInputStream input) {
		int messageOpcode = -1;
		java.io.ByteArrayOutputStream message = new java.io.ByteArrayOutputStream();
		try {
			while (true) {
				int b0 = input.readUnsignedByte();
				int b1 = input.readUnsignedByte();
				boolean fin = (b0 & 0x80) != 0;
				int opcode = b0 & 0x0F;
				if ((b0 & 0x70) != 0)
					throw new IOException("The server sent a frame with reserved bits set");
				if ((b1 & 0x80) != 0)
					throw new IOException("The server sent a masked frame");

				long length = b1 & 0x7F;
				if (length == 126)
					length = input.readUnsignedShort();
				else if (length == 127)
					length = input.readLong();
				if (length < 0 || length > Integer.MAX_VALUE - 8)
					throw new IOException("The server sent a frame that is too large");

				byte[] payload = new byte[(int) length];
				input.readFully(payload);

				if (opcode >= 0x8) {
					if (!fin || length > 125)
						throw new IOException("The server sent an invalid control frame");
					if (opcode == OP_CLOSE) {
						onCloseFrame(payload);
						return;
					}
					if (opcode == OP_PING)
						enqueue(OP_PONG, payload);
					continue; // ignore pongs
				}

				if (opcode == OP_CONTINUATION) {
					if (messageOpcode == -1)
						throw new IOException("The server sent an unexpected continuation frame");
				} else if (opcode == OP_TEXT || opcode == OP_BINARY) {
					if (messageOpcode != -1)
						throw new IOException("The server started a message before finishing the last one");
					messageOpcode = opcode;
				} else {
					throw new IOException("The server sent an unknown frame type " + opcode);
				}

				message.write(payload);
				if (!fin)
					continue;

				byte[] data = message.toByteArray();
				message.reset();
				int type = messageOpcode;
				messageOpcode = -1;

				Listener listener = _listener;
				if (listener == null)
					continue;
				if (type == OP_TEXT)
					listener.onText(new String(data, UTF8));
				else
					listener.onBinary(data);
			}
		} catch (Exception e) {
			boolean expected;
			synchronized (this) { expected = _state == CLOSING || _state == CLOSED; }
			if (expected)
				shutdown();
			else
				fail(e);
		}
	}

	void onCloseFrame(byte[] payload) {
		int code = payload.length >= 2 ? ((payload[0] & 0xFF) << 8) | (payload[1] & 0xFF) : 1000;
		synchronized (this) {
			if (_state == OPEN)
				_state = CLOSING;
		}
		// Answer the server's close, then end the connection.
		final int reply = code == 1005 || code == 1006 || code == 1015 ? 1000 : code;
		ExecutorService writer = _writer;
		try {
			writer.execute(new Runnable() {
				public void run() {
					sendClose(reply);
					shutdown();
				}
			});
		} catch (Exception e) {
			shutdown();
		}
	}

	// Sending

	void enqueue(final int opcode, final byte[] payload) {
		ExecutorService writer;
		synchronized (this) {
			if (_state != CONNECTING && _state != OPEN && !(opcode == OP_PONG && _state == CLOSING))
				return;
			writer = _writer;
		}
		try {
			writer.execute(new Runnable() {
				public void run() {
					try {
						writeFrame(opcode, payload);
					} catch (Exception e) {
						fail(e);
					}
				}
			});
		} catch (Exception e) {
			// the writer was shut down; the connection is ending
		}
	}

	void sendClose(int code) {
		synchronized (this) {
			if (_closeSent)
				return;
			_closeSent = true;
		}
		try {
			writeFrame(OP_CLOSE, new byte[] { (byte) (code >> 8), (byte) code });
		} catch (Exception e) {
			shutdown();
		}
	}

	void writeFrame(int opcode, byte[] payload) throws IOException {
		OutputStream output;
		synchronized (this) { output = _output; }
		if (output == null)
			return;

		int length = payload.length;
		int headerLength = length <= 125 ? 2 : length <= 0xFFFF ? 4 : 10;
		byte[] frame = new byte[headerLength + 4 + length];
		frame[0] = (byte) (0x80 | opcode);
		if (length <= 125) {
			frame[1] = (byte) (0x80 | length);
		} else if (length <= 0xFFFF) {
			frame[1] = (byte) (0x80 | 126);
			frame[2] = (byte) (length >> 8);
			frame[3] = (byte) length;
		} else {
			frame[1] = (byte) (0x80 | 127);
			for (int i = 0; i < 8; i++)
				frame[2 + i] = (byte) ((long) length >> (56 - 8 * i));
		}

		byte[] mask = new byte[4];
		_random.nextBytes(mask);
		System.arraycopy(mask, 0, frame, headerLength, 4);
		int offset = headerLength + 4;
		for (int i = 0; i < length; i++)
			frame[offset + i] = (byte) (payload[i] ^ mask[i & 3]);

		output.write(frame);
		output.flush();
	}

	// Ending

	void fail(Exception e) {
		Listener listener = null;
		synchronized (this) {
			if (!_errored && _state != CLOSED && _state != CLOSING) {
				_errored = true;
				listener = _listener;
			}
		}
		if (listener != null) {
			String message = e.getMessage();
			listener.onError(message != null ? message : e.toString());
		}
		shutdown();
	}

	void shutdown() {
		Socket socket;
		boolean notify;
		synchronized (this) {
			if (_state == CLOSED)
				return;
			_state = CLOSED;
			notify = _started;
			socket = _socket;
			_socket = null;
			_output = null;
			if (_writer != null)
				_writer.shutdown();
			if (_timer != null)
				_timer.shutdownNow();
		}
		if (socket != null) {
			try {
				socket.close();
			} catch (IOException e) {
			}
		}
		Listener listener = _listener;
		if (notify && listener != null)
			listener.onClose();
	}
}
