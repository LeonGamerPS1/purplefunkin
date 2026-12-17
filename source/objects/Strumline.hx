package objects;

import flixel.util.FlxSignal;
import ui.PreferencesMenu;
import flixel.util.FlxSort;
import flixel.FlxG;
import flixel.group.FlxGroup;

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

	public var type:StrumlineType = OPPONENT;
	public var ux:Float = 0;
	public var py:Float = 0;

	public var scrollSpeed:Float = 1;

	public var attachedCharacter:Character;

	public var onNoteHit:FlxTypedSignal<Note->Strumline->Void>;
	public var onNoteMiss:FlxTypedSignal<Int->Strumline->Void>;

	public function new(centerX:Float, yPos:Float = 50, type:StrumlineType, keys:Int = 4)
	{
		super();
		onNoteHit = new FlxTypedSignal<Note->Strumline->Void>();
		onNoteMiss = new FlxTypedSignal<Int->Strumline->Void>();

		strums = new FlxTypedGroup<StrumArrow>();
		add(strums);

		notes = new FlxTypedGroup<Note>();
		add(notes);

		ux = centerX;
		py = yPos;

		regenStrums(keys);
	}

	function regenStrums(keys:Int)
	{
		strums.killMembers();
		for (i in 0...keys)
		{
			var strum = strums.recycle(StrumArrow);
			strum.setup(i, PlayState.curStage.indexOf('school') != -1);
			strum.y = py;
			strum.x = FlxG.width * ux;
			strum.x += Note.swagWidth * i;
			strum.x -= Note.swagWidth * keys * .5;
		}
	}

	public var unspawnedNotes:Array<Note> = [];

	public function makeUnspawnedNote(time:Float = 0, dir:Int = 0, sustainLength:Float = 0, altNote:Bool = false, stepLength:Float = 0)
	{
		var prevNote = unspawnedNotes[unspawnedNotes.length - 1];
		var note = new Note(time, dir, prevNote, false);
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
					var sustain:Note = new Note(time + (stepLength * i) + 3, dir, unspawnedNotes[unspawnedNotes.length - 1], true);
					sustain.altNote = note.altNote;
					sustain.offsetY += note.height * .5;
					sustain.sustainLength = stepLength;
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
		notes.sort(FlxSort.byY, PreferencesMenu.getPref('downScroll') ? FlxSort.ASCENDING : FlxSort.DESCENDING);
	}

	override function update(elapsed:Float)
	{
		while (unspawnedNotes[0] != null && unspawnedNotes[0].strumTime <= Conductor.songPosition + (1500 / scrollSpeed))
		{
			var n = unspawnedNotes[0];
			unspawnedNotes.shift();
			notes.add(n);
		}
		super.update(elapsed);

		for (note in notes)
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

		if (note.strumTime <= Conductor.songPosition - (350 / scrollSpeed) || note.tooLate)
		{
			if(type.isPlayer() && (!note.wasGoodHit || note.tooLate))
				onNoteMiss.dispatch(note.noteData, this);
			killNote(note);
		}
	}

	public function hitNote(note:Note, ?s:StrumArrow)
	{
		s?.playAnim('confirm', true, type.opponent() ? 0.15 : 0);
		attachedCharacter?.sing(note.noteData % 4, note.altNote);
		note.wasEvilHit = true;

		onNoteHit.dispatch(note, this);
		note.wasGoodHit = true;
		if (!note.isSustainNote)
			killNote(note);
	}

	public function killNote(note:Note)
	{
		note.destroy();
		notes.remove(note, true);
	}
}
