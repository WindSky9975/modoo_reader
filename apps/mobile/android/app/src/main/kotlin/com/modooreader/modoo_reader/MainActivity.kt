package com.modooreader.modoo_reader

import com.ryanheise.audioservice.AudioServiceActivity

/**
 * audio_service needs the activity to extend [AudioServiceActivity] so the
 * foreground service it starts is bound to this activity; a plain
 * FlutterActivity loses the binding when the app goes to the background and
 * the notification stops controlling playback.
 */
class MainActivity : AudioServiceActivity()
