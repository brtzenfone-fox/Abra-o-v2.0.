import 'package:audio_service/audio_service.dart';

class MyAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  static final MyAudioHandler _instance = MyAudioHandler._internal();
  factory MyAudioHandler() => _instance;

  MyAudioHandler._internal() {
    _init();
  }

  void _init() {
    playbackState.add(PlaybackState(
      controls: [MediaControl.play, MediaControl.stop],
      systemActions: const {
        MediaAction.seek,
        MediaAction.playPause,
      },
      androidCompactActionIndices: const [0],
      playing: false,
      processingState: AudioProcessingState.ready,
    ));
    
    mediaItem.add(const MediaItem(
      id: 'assistente_bordo_audio',
      album: 'Assistente de Bordo',
      title: 'Central Unificada',
      artist: 'Sistema Ativo',
      duration: Duration(seconds: 0),
    ));
  }

  // Updates screen with Speaking state
  void setSpeaking(bool isSpeaking, {String text = ''}) {
    playbackState.add(playbackState.value.copyWith(
      playing: isSpeaking,
      controls: isSpeaking 
          ? [MediaControl.pause, MediaControl.stop]
          : [MediaControl.play, MediaControl.stop],
    ));
    
    mediaItem.add(MediaItem(
      id: 'assistente_bordo_audio',
      album: 'Assistente de Bordo',
      title: isSpeaking ? 'Falando...' : 'Central Unificada',
      artist: text.isNotEmpty ? text : 'Sistema de Voz Ativo',
    ));
  }

  // Updates screen with Listening state
  void setListening(bool isListening) {
    playbackState.add(playbackState.value.copyWith(
      playing: isListening,
      controls: isListening
          ? [MediaControl.pause, MediaControl.stop]
          : [MediaControl.play, MediaControl.stop],
    ));
    
    mediaItem.add(MediaItem(
      id: 'assistente_bordo_audio',
      album: 'Assistente de Bordo',
      title: isListening ? 'Ouvindo cabine...' : 'Central Unificada',
      artist: isListening ? 'Aguardando comando de voz...' : 'Sistema de Voz Ativo',
    ));
  }

  // Updates screen with Processing / Thinking state
  void setThinking() {
    playbackState.add(playbackState.value.copyWith(
      playing: true,
      controls: [MediaControl.stop],
    ));
    
    mediaItem.add(const MediaItem(
      id: 'assistente_bordo_audio',
      album: 'Assistente de Bordo',
      title: 'Pensando...',
      artist: 'Processando clima, trânsito e Bíblia',
    ));
  }

  @override
  Future<void> play() async {
    playbackState.add(playbackState.value.copyWith(
      playing: true,
      controls: [MediaControl.pause, MediaControl.stop],
    ));
  }

  @override
  Future<void> pause() async {
    playbackState.add(playbackState.value.copyWith(
      playing: false,
      controls: [MediaControl.play, MediaControl.stop],
    ));
  }
}
