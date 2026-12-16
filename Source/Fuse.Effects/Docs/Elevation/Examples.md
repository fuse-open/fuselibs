A card raised a little above the page:
```xml
	<Rectangle Color="White" CornerRadius="8" Width="200" Height="100">
	    <Elevation Level="4" />
	</Rectangle>
```

The level can be animated, to lift a button while it is pressed:
```xml
	<Rectangle ux:Name="button" Color="White" CornerRadius="8" Width="200" Height="60">
	    <Elevation ux:Name="lift" Level="2" />
	    <WhilePressed>
	        <Change lift.Level="8" Duration="0.15" />
	    </WhilePressed>
	</Rectangle>
```
