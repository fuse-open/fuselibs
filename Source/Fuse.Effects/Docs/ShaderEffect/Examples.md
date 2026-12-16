Bend an image with a wave. The shader is written as the content of the effect, and `uParam` carries the numbers.

```xml
<GraphicsView>
	<Image File="photo.png" Width="160" Height="100">
		<ShaderEffect Param="0.04, 18, 0, 0">
			vec4 effect(vec2 uv) {
				uv.x += uParam.x * sin(uv.y * uParam.y);
				return texture2D(uTexture, uv);
			}
		</ShaderEffect>
	</Image>
</GraphicsView>
```

Set `Animated` to use `uTime`, which counts the seconds since the effect was rooted.

```xml
<ShaderEffect Animated="true" Param="0.03, 20, 4, 0">
	vec4 effect(vec2 uv) {
		float t = uTime * uParam.z;
		uv += uParam.x * vec2(sin(uv.y * uParam.y + t), cos(uv.x * uParam.y + t));
		return texture2D(uTexture, uv);
	}
</ShaderEffect>
```

Pass values to the shader with @ShaderFloat and @ShaderVector, and read a second image with `File`.

```xml
<ShaderEffect File="texture.png">
	<ShaderFloat UniformName="uAmount" Value="0.8"/>
	<ShaderVector UniformName="uTint" Value="#ff3300"/>
	uniform float uAmount;
	uniform vec4 uTint;
	vec4 effect(vec2 uv) {
		vec4 c = texture2D(uTexture, uv);
		vec4 t = sampleImage(uv);
		return vec4(mix(c.rgb, uTint.rgb * t.rgb, uAmount) * c.a, c.a);
	}
</ShaderEffect>
```

React to the pointer with `uPointer`:

```xml
<Rectangle Color="#3b82f6" Width="200" Height="120">
	<ShaderEffect>
		vec4 effect(vec2 uv) {
			vec4 c = texture2D(uTexture, uv);
			float d = distance(uv * vec2(1.6, 1.0), uPointer.xy * vec2(1.6, 1.0));
			float glow = smoothstep(0.35, 0.0, d) * (0.4 + 0.6 * uPointer.z);
			return vec4(c.rgb + glow * c.a, c.a);
		}
	</ShaderEffect>
</Rectangle>
```
