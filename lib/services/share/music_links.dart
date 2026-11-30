import 'package:linefm_radio/domain/track.dart';

/// Links to music services (spec 2.2). Apple Music uses trackViewUrl from the
/// iTunes hit, the others are search links.
class MusicLinks {
  const MusicLinks._();

  static String _query(Track t) =>
      Uri.encodeQueryComponent('${t.artist} ${t.title}');

  static Uri spotify(Track t) => Uri.parse(
    'https://open.spotify.com/search/${Uri.encodeComponent('${t.artist} ${t.title}')}',
  );

  static Uri youtubeMusic(Track t) =>
      Uri.parse('https://music.youtube.com/search?q=${_query(t)}');

  static Uri? appleMusic(String? trackViewUrl) =>
      trackViewUrl == null ? null : Uri.tryParse(trackViewUrl);
}
