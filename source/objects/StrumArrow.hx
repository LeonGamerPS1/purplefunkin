package objects;

import ui.PreferencesMenu;

class StrumArrow extends flixel.FlxSprite
{
	public var resetTimer:Float = 0;
	public var lane:Int = 0;
	public var isPixel:Bool = false;

	public static var directions = ['left', 'down', 'up', 'right'];

	public static var directionArray = [[2], [0, 3], [0, 1, 3], [0, 1, 2, 3], [0, 1, 2, 2, 3], [0, 2, 3, 0, 1, 3]];

	public var downScroll(default, null):Bool = PreferencesMenu.getPref('downscroll');

	public function new(ln:Int = 0, isPixel:Bool = false)
	{
		super();

		setup(ln, isPixel);
	}

	public function setup(ln:Int = 0, isPixel:Bool = false)
	{
		revive();
		resetTimer = 0;
		lane = ln;

		this.isPixel = isPixel;

		reloadNote();
	}

	public function reloadNote()
	{
		var scale = .7;
		if (!isPixel)
		{
			final dir = directions[lane];

			frames = Paths.getSparrowAtlas('NOTE_assets');
			animation.addByPrefix('static', 'arrow' + dir.toUpperCase(), 24, true);
			animation.addByPrefix('pressed', dir + ' press', 24, false);
			animation.addByPrefix('confirm', dir + ' confirm', 24, false);
			antialiasing = true;
		}
		else
		{
			loadGraphic(Paths.image('weeb/pixelUI/arrows-pixels', 'week6'), true, 17, 17);
			antialiasing = false;
			scale = PlayState.daPixelZoom;
			animation.add('static', [lane], 12);
			animation.add('pressed', [lane + 4, lane + 8], 12, false);
			animation.add('confirm', [lane + 12, lane + 16], 12, false);

			scale = 6;
		}
		this.scale.set(scale, scale);
		playAnim('static');
		updateHitbox();
		centerOffsets();
	}

	public function playAnim(anim:String, force:Bool = false, t:Float = 0)
	{
		animation.play(anim, force);

		resetTimer = t;
		if (animation.curAnim != null)
		{
			centerOffsets();
			centerOrigin();
		}
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (resetTimer > 0)
		{
			resetTimer -= elapsed;
			if (resetTimer <= 0)
			{
				resetTimer = 0;
				playAnim('static');
			}
		}
	}
}
