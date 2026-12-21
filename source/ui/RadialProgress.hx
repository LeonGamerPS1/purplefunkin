package ui;

import flixel.util.FlxColor;
import flixel.FlxSprite;
import flixel.system.FlxAssets.FlxShader;

class RadialDial extends FlxSprite
{
	public var max:Float = 1;
	public var value(default, set):Float;

	public var dialShader = new RadialProgressShader();

	function set_value(v:Float):Float
	{
		if (value == v)
			return v;
		dialShader.progress.value = [v / max];
		value = v;
		return v;
	}

	public function new()
	{
		super();
		shader = dialShader;
		value = 0;

		makeGraphic(125, 125, 0x0A000000);
	}
}

class RadialProgressShader extends FlxShader
{
	@:glFragmentSource('
        #pragma header

        uniform float progress;
        uniform float thickness;
        uniform vec4 fillColor;
        uniform vec4 bgColor;

        void main()
        {
            vec2 uv = openfl_TextureCoordv * 2.0 - 1.0;

            float dist = length(uv);
            float outer = smoothstep(0.99, 0.97, dist);
            float inner = smoothstep(0.98 - thickness - 0.01, 0.98 - thickness + 0.01, dist);
            float ring = outer * inner;

            float angle = atan(uv.x, uv.y) / 6.28318530718 + 0.5;
            float fillMask = step(angle, clamp(progress, 0.0, 1.0));

            vec4 finalColor = mix(bgColor, fillColor, fillMask);
            gl_FragColor = vec4(finalColor.rgb * finalColor.a, finalColor.a) * ring * openfl_Alphav;
        }
    ')
	public function new()
	{
		super();
		progress.value = [1.0];
		thickness.value = [0.3];
		fillColor.value = [1, 1, 1, 1];
		bgColor.value = [0, 0, 0, 1];
	}
}
