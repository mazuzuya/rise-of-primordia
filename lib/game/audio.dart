// Sound hooks. The game calls these exactly where the JS build played its
// synthesized sounds and music; the actual audio is added later, so for now
// they only keep the muted state the pause screen shows.
class GameAudio {
  bool muted = false;
  String? music;

  /// One-shot sound: tap, blocked, pickup, evolve, hit, eat, bite, hurt, lose,
  /// skill, ult, dash, jump, gate, roar, telegraph, win, dna.
  void play(String name, [double volume = 1]) {
    if (muted) return;
    // TODO(audio): play the sound effect `name`.
  }

  /// Background loop: sea, land, boss.
  void setMusic(String name) {
    music = name;
    // TODO(audio): crossfade to the `name` loop.
  }

  void setMuted(bool value) => muted = value;

  /// First user input (browsers need a gesture before audio can start).
  void unlock() {}
}
