The quickest way is a preset. The following makes an @Image grayscale:
```xml
	<Image File="photo.png">
	    <ColorTransform Preset="Grayscale" />
	</Image>
```
The presets are `Grayscale`, `Sepia`, `Invert`, `Warm` and `Cool`, and `Amount` mixes them with the original colours, so a preset can be animated in:
```xml
	<Image File="photo.png">
	    <ColorTransform Preset="Sepia" Amount="0.6" />
	</Image>
```

The following example turns an @Image into sepia.
```xml
	<Image File="photo.png">
	    <ColorTransform Matrix="0.393, 0.769, 0.189, 0, 0
	                            0.349, 0.686, 0.168, 0, 0
	                            0.272, 0.534, 0.131, 0, 0
	                            0,     0,     0,     1, 0" />
	</Image>
```

`Amount` mixes the matrix with the original colours, so it can be animated.
```xml
	<Panel ux:Name="card">
	    <ColorTransform ux:Name="grade" Matrix="0.393, 0.769, 0.189, 0, 0  0.349, 0.686, 0.168, 0, 0  0.272, 0.534, 0.131, 0, 0  0, 0, 0, 1, 0" Amount="0" />
	    <WhilePressed>
	        <Change grade.Amount="1" Duration="0.2" />
	    </WhilePressed>
	</Panel>
```
