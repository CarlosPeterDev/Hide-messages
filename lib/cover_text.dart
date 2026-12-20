import 'dart:convert';
import 'dart:math';

/// Harmless everyday sentences used as cover text when the user leaves it empty.
const _en = [
  'Hey, are we still on for lunch tomorrow?',
  'Running a few minutes late, see you soon.',
  'Thanks for sending that over, I will take a look tonight.',
  'Did you see the weather forecast for the weekend?',
  'Can you pick up some bread on your way home?',
  'Just got back, the traffic was terrible today.',
  'Happy birthday! Hope you have a wonderful day.',
  'Let me know when you are free to talk.',
  'I will call you back after the meeting.',
  'That movie last night was actually pretty good.',
  'Good morning! Hope you slept well.',
  'Don\'t forget to bring the charger tomorrow.',
];

const _ar = [
  'صباح الخير، عامل إيه النهاردة؟',
  'هعدي عليك بعد الشغل لو مفيش مانع.',
  'شكراً على المساعدة، تعبتك معايا.',
  'تمام، نتقابل بكرة إن شاء الله.',
  'ابعتلي الملف لما تخلص من فضلك.',
  'كل سنة وانت طيب، عقبال كل سنة.',
  'أنا في الطريق، دقايق وأكون عندك.',
  'هكلمك بعد الاجتماع على طول.',
];

/// Builds a cover text at least as long (in bytes) as [secretBytes], capped so
/// it stays natural. [arabic] picks the Arabic sentences.
String suggestCover({required int secretBytes, bool arabic = false, Random? rnd}) {
  final r = rnd ?? Random();
  final pool = [...(arabic ? _ar : _en)]..shuffle(r);
  final target = secretBytes.clamp(1, 400);
  final out = StringBuffer();
  var i = 0;
  do {
    if (out.isNotEmpty) out.write(' ');
    out.write(pool[i % pool.length]);
    i++;
  } while (utf8.encode(out.toString()).length < target && i < pool.length);
  return out.toString();
}
