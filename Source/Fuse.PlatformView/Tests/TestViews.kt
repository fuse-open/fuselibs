package com.fuse.platformview

import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.livedata.observeAsState
import com.fuse.android.kt.PlatformViewData
import com.fuse.android.kt.PlatformViewRegistry

object PlatformViewSetup {
    @JvmStatic
    fun install() {
        PlatformViewRegistry.register("EchoView") { data -> EchoView(data) }
        PlatformViewRegistry.register("OtherView") { _ -> Text("other") }
    }
}

@Composable
fun EchoView(data: PlatformViewData) {
    val text by data.getString.observeAsState("")

    DisposableEffect(Unit) {
        data.onCommand = { command, arguments ->
            when (command) {
                "echo" -> data.eventCallback("echoed", arguments)
                "setNative" -> {
                    data.updateString("fromNative")
                    data.updateBool(true)
                    data.updateInteger(42)
                }
                "report" -> data.eventCallback(
                    "reported",
                    "${data.getString.value}|${data.getBool.value}|${data.getInteger.value}"
                )
            }
        }
        onDispose { data.onCommand = { _, _ -> } }
    }

    Text(text)
}
