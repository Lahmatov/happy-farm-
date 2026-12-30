/// Server error texts are English identifiers; show Russian to the player.
const _ru = {
  'not enough coins': 'Не хватает монет',
  'level too low': 'Нужен уровень выше',
  'plot locked': 'Грядка закрыта',
  'plot busy': 'Грядка занята',
  'not ready': 'Ещё не созрело',
  'nothing planted': 'Здесь ничего не посажено',
  'nothing to steal': 'Красть пока нечего',
  'already stolen from this plot': 'Здесь вы уже пробовали. Ждите новый урожай',
  'plot picked clean': 'Тут уже всё растащили',
  'not friends': 'Вы больше не соседи',
  'user not found': 'Игрок не найден',
  'cannot befriend yourself': 'Нельзя дружить с самим собой',
  'cannot steal from yourself': 'Нельзя красть у себя',
  'unauthorized': 'Нужно войти заново',
  'bad plot': 'Нет такой грядки',
  'unknown crop': 'Неизвестная культура',
  'all plots unlocked': 'Все грядки уже куплены',
  'unknown animal': 'Неизвестное животное',
  'bad slot': 'Нет такого загона',
  'slot busy': 'Загон занят',
  'no animal here': 'Здесь нет животного',
  'already have a dog': 'Собака у вас уже есть',
  'gift not ready': 'Подарок ещё не готов',
  'nothing to water': 'Поливать здесь уже нечего',
  'already watered': 'Вы уже полили эту грядку',
  'watered enough': 'Этой грядке воды уже хватит',
  'too many requests': 'Слишком много действий подряд. Подождите немного',
  'asked recently': 'Этот игрок недавно отказал. Попробуйте через сутки',
  'too many requests pending': 'Слишком много заявок ждут ответа. Попробуйте позже',
  'too many phrases': 'Слишком много сообщений. Попробуйте через час',
  'unknown phrase': 'Нет такой фразы',
  'name taken': 'Это имя уже занято',
  'name must be 2-20 chars': 'Имя: от 2 до 20 символов',
  'name has invisible chars': 'В имени есть невидимые символы, уберите их',
};

String localize(String serverMessage) => _ru[serverMessage] ?? serverMessage;

/// Short from a million on: «1,2 млн». Rounded down, so nobody seems richer than they are.
String formatCoins(int coins) {
  if (coins < 1000000) return '$coins';
  final (unit, name) = coins < 1000000000 ? (1000000, 'млн') : (1000000000, 'млрд');
  final whole = coins ~/ unit, tenth = coins * 10 ~/ unit % 10;
  return '$whole${whole >= 100 || tenth == 0 ? '' : ',$tenth'} $name';
}

String formatAgo(int seconds) {
  if (seconds < 60) return 'только что';
  if (seconds < 3600) return '${seconds ~/ 60} мин назад';
  if (seconds < 86400) return '${seconds ~/ 3600} ч назад';
  return '${seconds ~/ 86400} дн. назад';
}

String formatDuration(int seconds) {
  String two(int big, String a, int small, String b) => small == 0 ? '$big $a' : '$big $a $small $b';
  if (seconds < 60) return '$seconds с';
  if (seconds < 3600) return two(seconds ~/ 60, 'мин', seconds % 60, 'с');
  return two(seconds ~/ 3600, 'ч', (seconds % 3600) ~/ 60, 'мин');
}
