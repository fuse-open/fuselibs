The following example makes an @Image look disabled, by taking out the colour and lowering the contrast.
```xml
	<Image File="photo.png">
	    <ColorAdjust Saturation="0" Contrast="0.8" />
	</Image>
```

A monochrome icon can be recoloured with `Tint`. The alpha of the tint is the amount.
```xml
	<Image File="icon.png" Width="24" Height="24">
	    <ColorAdjust Tint="#3B82F6" />
	</Image>
```

The properties can be animated, for example to show a pressed state.
```xml
	<Panel ux:Name="button">
	    <ColorAdjust ux:Name="adjust" />
	    <WhilePressed>
	        <Change adjust.Brightness="-0.15" Duration="0.1" />
	    </WhilePressed>
	</Panel>
```
