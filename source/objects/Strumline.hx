package objects;

import flixel.input.keyboard.FlxKey;
import flixel.util.FlxSignal;
import ui.PreferencesMenu;
import flixel.util.FlxSort;
import flixel.FlxG;
import flixel.group.FlxGroup;

using StringTools;

enum abstract StrumlineType(Int)
{
	var OPPONENT = 1;
	var PLAYER = 2;

	public function isPlayer()
	{
		return !opponent();
	}

	public function opponent()
	{
		return this == 1;
	}
}

class Strumline extends FlxGroup
{
	public var strums:FlxTypedGroup<StrumArrow>;
	public var notes:FlxTypedGroup<Note>;
	public var holds:FlxTypedGroup<Note>;

	public var type:StrumlineType = OPPONENT;
	public var ux:Float = 0;
	public var py:Float = 0;

	public var scrollSpeed:Float = 1;

	public var attachedCharacter:Character;

	public var onNoteHit:FlxTypedSignal<Note->Strumline->Void>;
	public var onNoteMiss:FlxTypedSignal<Int->Strumline->Void>;

	public var controls:Controls = PlayerSettings.player1.controls;

	public function new(centerX:Float, yPos:Float = 50, type:StrumlineType, keys:Int = 5)
	{
		super();
		onNoteHit = new FlxTypedSignal<Note->Strumline->Void>();
		onNoteMiss = new FlxTypedSignal<Int->Strumline->Void>();

		strums = new FlxTypedGroup<StrumArrow>();
		add(strums);

		holds = new FlxTypedGroup<Note>();
		add(holds);

		notes = new FlxTypedGroup<Note>();
		add(notes);

		ux = centerX;
		py = yPos;

		regenStrums(keys);
	}


	var keys = 4;
	var multScale = .0;
	function regenStrums(keys:Int)
	{
		this.keys = keys;
		strums.killMembers();
		final mult = CoolUtil.toBaseFloat(4, keys);
		multScale = mult;
		var swagWidth = Note.swagWidth * mult;
		for (i in 0...keys)
		{
			var strum = strums.recycle(StrumArrow);
			strum.setup(i, PlayState.curStage.indexOf('school') != -1, keys - 1);
			strum.scale.set(strum.scale.x * mult, strum.scale.y * mult);
			strum.updateHitbox();
			strum.y = py;
			strum.x = FlxG.width * ux;
			strum.x += swagWidth * i;
			strum.x -= swagWidth * keys * .5;
		}
	}

	public var unspawnedNotes:Array<Note> = [];

	public function makeUnspawnedNote(time:Float = 0, dir:Int = 0, sustainLength:Float = 0, altNote:Bool = false, stepLength:Float = 0)
	{
		var prevNote = unspawnedNotes[unspawnedNotes.length - 1];
		var note = new Note(time, dir, prevNote, false, keys - 1);
		note.scale.set(note.scale.x * multScale,note.scale.y * multScale);
		note.updateHitbox();
		note.centerOffsets();
		note.centerOrigin();
		note.sustainLength = sustainLength;
		note.altNote = altNote;
		unspawnedNotes.push(note);

		if (sustainLength > 0)
		{
			var pieces = Math.floor(sustainLength / stepLength);
			if (pieces > 1)
			{
				for (i in 0...pieces)
				{
					var sustain:Note = new Note(time + (stepLength * i) + 3, dir, unspawnedNotes[unspawnedNotes.length - 1], true, keys - 1);
					sustain.altNote = note.altNote;
					sustain.offsetY += note.height * .5;
					sustain.sustainLength = stepLength;
					sustain.scale.x *= multScale;
					sustain.updateHitbox();
					sustain.centerOffsets();
					sustain.centerOrigin();
					//sustain.origin.y = 0;
					unspawnedNotes.push(sustain);
				}
			}
		}
	}

	public function afterLoad()
	{
		@:privateAccess
		unspawnedNotes.sort(PlayState.sortByShit);
	}

	public function beatHit()
	{
		notes.sort(PlayState.sortNotes);
		holds.sort(FlxSort.byY);
	}

	public function onKeyBeatin8():Void
	{
		var holdArray:Array<Bool> = [controls.NOTE_LEFT, controls.NOTE_DOWN, controls.NOTE_UP, controls.NOTE_RIGHT];
		var pressArray:Array<Bool> = [
			controls.NOTE_LEFT_P,
			controls.NOTE_DOWN_P,
			controls.NOTE_UP_P,
			controls.NOTE_RIGHT_P
		];
		var releaseArray:Array<Bool> = [
			controls.NOTE_LEFT_R,
			controls.NOTE_DOWN_R,
			controls.NOTE_UP_R,
			controls.NOTE_RIGHT_R
		];

		for (strum in strums)
		{
			if (pressArray[strum.lane])
				strum.playAnim('pressed');
			if (releaseArray[strum.lane])
				strum.playAnim('static');
		}

		// HOLDS, check for sustain notes
		if (holdArray.contains(true))
		{
			for (hold in holds)
			{
				if (!hold.wasGoodHit && hold.isSustainNote && hold.canBeHit && holdArray[hold.noteData])
					hitNote(hold);
			}
		}

		if (pressArray.contains(true))
		{
			attachedCharacter.holdTimer = 0;

			var possibleNotes:Array<Note> = []; // notes that can be hit
			var directionList:Array<Int> = []; // directions that can be hit
			var dumbNotes:Array<Note> = []; // notes to kill later

			notes.forEachAlive(function(daNote:Note)
			{
				if (daNote.canBeHit && daNote.mustPress && !daNote.tooLate && !daNote.wasGoodHit)
				{
					if (directionList.contains(daNote.noteData))
					{
						for (coolNote in possibleNotes)
						{
							if (coolNote.noteData == daNote.noteData && Math.abs(daNote.strumTime - coolNote.strumTime) < 10)
							{ // if it's the same note twice at < 10ms distance, just delete it
								// EXCEPT u cant delete it in this loop cuz it fucks with the collection lol
								dumbNotes.push(daNote);
								break;
							}
							else if (coolNote.noteData == daNote.noteData && daNote.strumTime < coolNote.strumTime)
							{ // if daNote is earlier than existing note (coolNote), replace
								possibleNotes.remove(coolNote);
								possibleNotes.push(daNote);
								break;
							}
						}
					}
					else
					{
						possibleNotes.push(daNote);
						directionList.push(daNote.noteData);
					}
				}
			});

			for (note in dumbNotes)
			{
				FlxG.log.add("killing dumb ass note at " + note.strumTime);
				killNote(note);
			}

			possibleNotes.sort((a, b) -> Std.int(a.strumTime - b.strumTime));

			if (PlayState.practiceMode)
				hitNote(possibleNotes[0]);
			else if (possibleNotes.length > 0)
			{
				for (shit in 0...pressArray.length)
				{ // if a direction is hit that shouldn't be
					if (pressArray[shit] && !directionList.contains(shit))
						onNoteMiss.dispatch(shit, this);
				}
				for (coolNote in possibleNotes)
				{
					if (pressArray[coolNote.noteData])
						hitNote(coolNote);
				}
			}
			else {}
		}

		var boyfriend = attachedCharacter;
		if (boyfriend == null)
			return;
		if (boyfriend.holdTimer > Conductor.stepCrochet * 4 * 0.001 && !holdArray.contains(true))
		{
			if (boyfriend.animation.curAnim.name.startsWith('sing') && !boyfriend.animation.curAnim.name.endsWith('miss'))
			{
				boyfriend.playAnim('idle');
			}
		}
	}

	override function update(elapsed:Float)
	{
		while (unspawnedNotes[0] != null && unspawnedNotes[0].strumTime <= Conductor.songPosition + (1500 / scrollSpeed))
		{
			var n = unspawnedNotes[0];
			unspawnedNotes.shift();
			var notes = !n.isSustainNote ? notes : holds;
			notes.add(n);
		}
		super.update(elapsed);

		if (type.isPlayer())
			onKeyBeatin8();

		for (note in notes)
		{
			updateNote(note);
		}

		for (note in holds)
		{
			updateNote(note);
		}
	}

	public function updateNote(note:Note)
	{
		var strum = strums.members[note.noteData];
		note.x = strum.x + note.offsetX;
		note.y = strum.y + note.getDistance(scrollSpeed, strum.downScroll) + note.offsetY;
		if (note.isSustainNote && strum.downScroll)
			note.y -= note.frameHeight * note.scale.y;
		if (note.isSustainNote)
			note.clipSus(strum);
		note.mustPress = type.isPlayer();

		if (type.opponent() && note.wasGoodHit && !note.wasEvilHit)
		{
			hitNote(note, strum);
		}

		if (note.strumTime <= Conductor.songPosition - (350) || note.tooLate)
		{
			if (type.isPlayer() && (!note.wasGoodHit || note.tooLate))
				onNoteMiss.dispatch(note.noteData, this);
			killNote(note);
		}
	}

	public function hitNote(note:Note, ?s:StrumArrow)
	{
		s ??= strums.members[note.noteData];
		s.playAnim('confirm', true, type.opponent() ? 0.15 : 0);
		attachedCharacter?.sing(note.laneArrow, note.altNote);
		note.wasEvilHit = true;

		onNoteHit.dispatch(note, this);
		note.wasGoodHit = true;
		if (!note.isSustainNote)
			killNote(note);
	}

	public function killNote(note:Note)
	{
		note.destroy();
		var notes = !note.isSustainNote ? notes : holds;
		notes.remove(note, true);
	}
}
