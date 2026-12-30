class Crop {
  final String id;
  final String name;
  final int seedPrice;
  final int growSeconds;
  final int yieldCount;
  final int sellPrice;
  final int xp;
  final int unlockLevel;

  const Crop({
    required this.id,
    required this.name,
    required this.seedPrice,
    required this.growSeconds,
    required this.yieldCount,
    required this.sellPrice,
    required this.xp,
    required this.unlockLevel,
  });

  factory Crop.fromJson(Map<String, dynamic> j) => Crop(
        id: j['id'] as String,
        name: j['name'] as String,
        seedPrice: j['seedPrice'] as int,
        growSeconds: j['growSeconds'] as int,
        yieldCount: j['yieldCount'] as int,
        sellPrice: j['sellPrice'] as int,
        xp: j['xp'] as int,
        unlockLevel: j['unlockLevel'] as int,
      );
}

class Plot {
  final int index;
  final bool unlocked;
  final String? cropId;
  final int? plantedAt;
  final int? readyAt;
  final bool ready;

  /// Whether we have watered this planting of a neighbour. Null when the server does not say:
  /// our own plot, or a server without watering.
  final bool? wateredByMe;
  final int waterings;

  /// We have already tried to take this crop of a neighbour; one try is all we get.
  final bool stolenByMe;

  const Plot({
    required this.index,
    required this.unlocked,
    this.cropId,
    this.plantedAt,
    this.readyAt,
    this.ready = false,
    this.wateredByMe,
    this.waterings = 0,
    this.stolenByMe = false,
  });

  /// The server takes one watering from each player and this many in all.
  static const maxWaterings = 3;
  bool get canWater => wateredByMe == false && waterings < maxWaterings;

  factory Plot.fromJson(Map<String, dynamic> j) => Plot(
        index: j['index'] as int,
        unlocked: j['unlocked'] as bool,
        cropId: j['cropId'] as String?,
        plantedAt: j['plantedAt'] as int?,
        readyAt: j['readyAt'] as int?,
        ready: j['ready'] as bool,
        wateredByMe: j['wateredByMe'] as bool?,
        waterings: j['waterings'] as int? ?? 0,
        stolenByMe: j['stolenByMe'] as bool? ?? false,
      );
}

class AnimalKind {
  final String id;
  final String name;
  final int price;
  final int produceSeconds;
  final String product;
  final int value;
  final int xp;
  final int unlockLevel;

  const AnimalKind({
    required this.id,
    required this.name,
    required this.price,
    required this.produceSeconds,
    required this.product,
    required this.value,
    required this.xp,
    required this.unlockLevel,
  });

  factory AnimalKind.fromJson(Map<String, dynamic> j) => AnimalKind(
        id: j['id'] as String,
        name: j['name'] as String,
        price: j['price'] as int,
        produceSeconds: j['produceSeconds'] as int,
        product: j['product'] as String,
        value: j['value'] as int,
        xp: j['xp'] as int,
        unlockLevel: j['unlockLevel'] as int,
      );
}

class Animal {
  final int slot;
  final String kind;
  final int lastCollectedAt;
  final int readyAt;

  const Animal({required this.slot, required this.kind, required this.lastCollectedAt, required this.readyAt});

  factory Animal.fromJson(Map<String, dynamic> j) => Animal(
        slot: j['slot'] as int,
        kind: j['kind'] as String,
        lastCollectedAt: j['lastCollectedAt'] as int,
        readyAt: j['readyAt'] as int,
      );
}

/// The gift of the day. [day] and [coins] describe the gift that is waiting or comes next.
class Daily {
  /// Shown in the gift window; the server decides what is really paid.
  static const rewards = [50, 75, 100, 150, 200, 250, 500];

  final int day;
  final int coins;
  final bool available;
  final int? nextAt;
  const Daily({required this.day, required this.coins, required this.available, this.nextAt});

  factory Daily.fromJson(Map<String, dynamic> j) =>
      Daily(day: j['day'] as int, coins: j['coins'] as int, available: j['available'] as bool, nextAt: j['nextAt'] as int?);

  bool isReady(int serverNow) => available || (nextAt != null && serverNow >= nextAt!);
}

/// Something a neighbour did on our farm.
class FarmEvent {
  final int id;
  final String kind;
  final int actorId;
  final String actorName;
  final String? cropId;
  final int coins;
  final String? phraseId;
  final int at;
  final bool unread;

  const FarmEvent({
    required this.id,
    required this.kind,
    required this.actorId,
    required this.actorName,
    this.cropId,
    this.coins = 0,
    this.phraseId,
    required this.at,
    this.unread = false,
  });

  factory FarmEvent.fromJson(Map<String, dynamic> j) => FarmEvent(
        id: j['id'] as int,
        kind: j['kind'] as String,
        actorId: j['actorId'] as int,
        actorName: j['actorName'] as String,
        cropId: j['cropId'] as String?,
        coins: j['coins'] as int? ?? 0,
        phraseId: j['phraseId'] as String?,
        at: j['at'] as int,
        unread: j['unread'] as bool? ?? false,
      );

  bool isLike(FarmEvent o) => kind == o.kind && actorId == o.actorId && cropId == o.cropId && phraseId == o.phraseId;
}

/// Runs of the same thing done by the same neighbour, newest first like [events].
List<List<FarmEvent>> groupEvents(List<FarmEvent> events) {
  final groups = <List<FarmEvent>>[];
  for (final e in events) {
    if (groups.isNotEmpty && groups.last.last.isLike(e)) {
      groups.last.add(e);
    } else {
      groups.add([e]);
    }
  }
  return groups;
}

class Phrase {
  final String id;
  final String text;
  const Phrase(this.id, this.text);

  factory Phrase.fromJson(Map<String, dynamic> j) => Phrase(j['id'] as String, j['text'] as String);
}

class Farm {
  final int id;
  final String name;
  final int coins;
  final int xp;
  final int level;
  final List<Plot> plots;
  final List<Animal> animals;
  final int animalSlots;
  final int plotUnlockPrice;
  final int serverTime;
  final bool dog;

  /// Null on a neighbour's farm and on a server without dogs.
  final int? dogPrice;
  final int dogUnlockLevel;
  final int unreadEvents;
  final int friendRequests; // players waiting for our answer
  final Daily? daily;

  const Farm({
    required this.id,
    required this.name,
    required this.coins,
    required this.xp,
    required this.level,
    required this.plots,
    this.animals = const [],
    this.animalSlots = 4,
    required this.plotUnlockPrice,
    required this.serverTime,
    this.dog = false,
    this.dogPrice,
    this.dogUnlockLevel = 1,
    this.unreadEvents = 0,
    this.friendRequests = 0,
    this.daily,
  });

  factory Farm.fromJson(Map<String, dynamic> j) => Farm(
        id: j['id'] as int,
        name: j['name'] as String,
        coins: j['coins'] as int,
        xp: j['xp'] as int,
        level: j['level'] as int,
        plots: (j['plots'] as List).map((p) => Plot.fromJson(p as Map<String, dynamic>)).toList(),
        // Tolerant of an older server that does not send animals yet.
        animals: (j['animals'] as List? ?? []).map((a) => Animal.fromJson(a as Map<String, dynamic>)).toList(),
        animalSlots: j['animalSlots'] as int? ?? 4,
        plotUnlockPrice: j['plotUnlockPrice'] as int,
        serverTime: j['serverTime'] as int,
        // An older server knows nothing of these.
        dog: j['dog'] as bool? ?? false,
        dogPrice: j['dogPrice'] as int?,
        dogUnlockLevel: j['dogUnlockLevel'] as int? ?? 1,
        unreadEvents: j['unreadEvents'] as int? ?? 0,
        friendRequests: j['friendRequests'] as int? ?? 0,
        daily: j['daily'] == null ? null : Daily.fromJson(j['daily'] as Map<String, dynamic>),
      );
}

class Friend {
  final int id;
  final String name;
  final int level;
  const Friend({required this.id, required this.name, required this.level});

  factory Friend.fromJson(Map<String, dynamic> j) =>
      Friend(id: j['id'] as int, name: j['name'] as String, level: j['level'] as int);
}

enum AnimalStage { empty, producing, ready }

Animal? animalAt(Farm farm, int slot) {
  for (final a in farm.animals) {
    if (a.slot == slot) return a;
  }
  return null;
}

AnimalStage animalStageOf(Animal? a, int serverNow) {
  if (a == null) return AnimalStage.empty;
  return serverNow >= a.readyAt ? AnimalStage.ready : AnimalStage.producing;
}

double animalProgress(Animal a, int serverNow) {
  final total = a.readyAt - a.lastCollectedAt;
  if (total <= 0) return 1;
  return ((serverNow - a.lastCollectedAt) / total).clamp(0.0, 1.0);
}

enum PlotStage { locked, empty, growing, ripe }

/// Visual stage of a plot. [serverNow] must be on the server clock, so the
/// player cannot make crops ripen by changing the phone's time.
PlotStage stageOf(Plot p, int serverNow) {
  if (!p.unlocked) return PlotStage.locked;
  if (p.cropId == null) return PlotStage.empty;
  final readyAt = p.readyAt;
  if (readyAt == null) return PlotStage.growing; // malformed payload: do not crash the render loop
  return serverNow >= readyAt ? PlotStage.ripe : PlotStage.growing;
}

/// 0..1 growth progress, 1 when ripe.
double growthProgress(Plot p, int serverNow) {
  if (p.cropId == null || p.plantedAt == null || p.readyAt == null) return 0;
  final total = p.readyAt! - p.plantedAt!;
  if (total <= 0) return 1;
  return ((serverNow - p.plantedAt!) / total).clamp(0.0, 1.0);
}

/// XP gathered inside the current level and how much the level takes. Display only: the server owns
/// XP and levels, and this mirrors its curve (level L spans 50*(L-1)^2 .. 50*L^2 XP).
({int have, int need}) levelXp(int xp, int level) {
  final lo = 50 * (level - 1) * (level - 1);
  return (have: xp - lo, need: 50 * level * level - lo);
}

double levelProgress(int xp, int level) {
  final l = levelXp(xp, level);
  return (l.have / l.need).clamp(0.0, 1.0);
}
