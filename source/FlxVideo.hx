package;

import haxe.Int64;
import flixel.group.FlxGroup.FlxTypedGroup;
import ui.RadialProgress.RadialDial;
import lime.app.Application;
import flixel.util.FlxTimer;
import flixel.FlxBasic;
import flixel.FlxG;
import flixel.FlxSprite;
#if VIDEO_WEB
import openfl.events.NetStatusEvent;
import openfl.media.Video;
import openfl.net.NetConnection;
import openfl.net.NetStream;
import flixel.util.FlxTimer;
#end
#if VIDEO_CPP
import hxvlc.flixel.FlxVideoSprite;
#end

typedef VideoType = #if VIDEO_SUPPORT #if VIDEO_WEB Video #else FlxVideoSprite #end #else Dynamic #end;

class FlxVideo extends flixel.group.FlxGroup
{
	var video:VideoType;
	#if VIDEO_WEB var netStream:NetStream; #end

	public var finishCallback:Void->Void;
	public var skipCircle:RadialDial;
	public var skipTimer:Float = 0;

	public var progressBar:FlxSprite;

	/**
	 * Doesn't actually do crap, only just a pleasant to use class    
	 */
	public function new(vidSrc:String)
	{
		super();

		#if VIDEO_SUPPORT
		initVideo(vidSrc);
		#else // if video support is off
		// if video support is off
		new FlxTimer().start(0.01, (t) -> finishVideo());
		#end

		skipCircle = new RadialDial();
		skipCircle.max = 4;
		skipCircle.value = 0;
		skipCircle.setPosition(10, 10);
		skipCircle.alpha = 0;
		skipCircle.scale.set(0.9, 0.9);
		skipCircle.dialShader.bgColor.value = [0.0, 0.0, 0.0, 0.0];
		add(skipCircle);

		progressBar = new FlxSprite();
		progressBar.makeGraphic(FlxG.width,10);
		progressBar.origin.set();
		progressBar.offset.set();
		progressBar.y = FlxG.height - progressBar.height;
		add(progressBar);
	}

	var alreadyDone = false;

	public function finishVideo():Void
	{
		if (alreadyDone)
			return;
		alreadyDone = true;

		#if VIDEO_WEB
		if (netStream != null)
		{
			netStream.dispose();
			netStream = null;
		}
		if (video != null)
		{
			FlxG.removeChild(video);
			video = null;
		}
		#end

		#if VIDEO_CPP
		if (video != null)
		{
			video.stop();
			remove(video, true);
			video.destroy();
			video = null;
		}
		#end

		if (finishCallback != null)
			finishCallback();
	}

	function initVideo(vidSrc:String)
	{
		// FOR HTML5
		#if VIDEO_WEB
		video = new Video();
		video.x = 0;
		video.y = 0;

		FlxG.addChildBelowMouse(video);

		var netConnection = new NetConnection();
		netConnection.connect(null);

		netStream = new NetStream(netConnection);
		netStream.client = {onMetaData: client_onMetaData};
		netConnection.addEventListener(NetStatusEvent.NET_STATUS, netConnection_onNetStatus);
		netStream.play(Paths.file(vidSrc));
		#end

		// FOR DESKTOP AND MOBILE
		#if VIDEO_CPP
		video = new FlxVideoSprite(null, 0, 0);
		video.antialiasing = true;
		video.bitmap.onEndReached.add(function():Void
		{
			if (video != null)
			{
				finishVideo();
			}
		});

		video.bitmap.onVideoFormatSetup.add(function():Void
		{
			if (video.bitmap != null && video.bitmap.bitmapData != null)
			{
				final scale:Float = Math.min(FlxG.width / video.bitmap.bitmapData.width, FlxG.height / video.bitmap.bitmapData.height);

				video.setGraphicSize(video.bitmap.bitmapData.width * scale, video.bitmap.bitmapData.height * scale);
				video.updateHitbox();
				video.screenCenter();
			}
		});
		video.bitmap.onEncounteredError.add(function(error:String)
		{
			CoolUtil.showAlert('$vidSrc Encountered error during Video Playing (Most likely not during loading but maybe?) ' + error,
				'FlxVideo (VIDEOSUPPORT_CPP) has encountered an error!');
			finishVideo();
			return;
		});
	
		video.bitmap.onPositionChanged.add(function(e){
			trace((e));
		});

		var videoIsHere = video.load(vidSrc);

		if (!videoIsHere)
		{
			CoolUtil.showAlert('You most likely misplaced the video file or the paths the game computed are wrong ($vidSrc) ',
				'FlxVideo has failed to load the video!');
			finishVideo();
			return;
		}
		trace('video is here=' + videoIsHere);
		trace('vidsrc=' + vidSrc);
		trace('can play video=' + video.play());
		add(video);
		#end
	}

	var skipped = false;

	#if VIDEO_WEB
	public function client_onMetaData(metaData:Dynamic)
	{
		video.attachNetStream(netStream);

		video.width = FlxG.width;
		video.height = FlxG.height;
	}

	private function netConnection_onNetStatus(event:NetStatusEvent):Void
	{
		if (event.info.code == 'NetStream.Play.Complete')
			finishVideo();
	}
	#end

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (FlxG.keys.pressed.ENTER)
		{
			skipTimer += elapsed;
		}
		else if (skipTimer > 0 && !FlxG.keys.pressed.ENTER)
			skipTimer -= elapsed;
		if (skipTimer < 0)
			skipTimer = 0;

		if (skipCircle.value != skipTimer)
			skipCircle.value = skipTimer;
		skipCircle.alpha = skipCircle.value * 2 / skipCircle.max;

		#if VIDEO_CPP
		if(video.bitmap.isPlaying)
			progressBar.scale.x = video.bitmap.position;
		#end
			
		if (!skipped && skipTimer > skipCircle.max)
		{
			skipped = true;
			#if VIDEO_CPP
			video.parseStop();
			video.stop();
			#end
			new FlxTimer().start(0.1, function(t)
			{
				finishVideo();
			});
		}
	}
}
