export interface Crop {
  id: string;
  name: string;
  seedPrice: number;
  growSeconds: number;
  yieldCount: number;
  sellPrice: number;
  xp: number;
  unlockLevel: number;
}

// Coins per hour rise with the unlock level, so a new crop is always worth unlocking. XP per hour
// falls with growing time, so short crops stay the fastest way to level up for an active player.
// Even with half the crop stolen a harvest still pays back its seed. Tests enforce all three.
export const CROPS: Crop[] = [
  { id: 'radish', name: 'Редис', seedPrice: 5, growSeconds: 60, yieldCount: 10, sellPrice: 1, xp: 2, unlockLevel: 1 },
  { id: 'wheat', name: 'Пшеница', seedPrice: 20, growSeconds: 300, yieldCount: 24, sellPrice: 2, xp: 8, unlockLevel: 1 },
  { id: 'carrot', name: 'Морковь', seedPrice: 40, growSeconds: 900, yieldCount: 27, sellPrice: 5, xp: 20, unlockLevel: 2 },
  { id: 'strawberry', name: 'Клубника', seedPrice: 90, growSeconds: 3600, yieldCount: 51, sellPrice: 10, xp: 65, unlockLevel: 3 },
  { id: 'tomato', name: 'Помидор', seedPrice: 60, growSeconds: 1800, yieldCount: 57, sellPrice: 5, xp: 36, unlockLevel: 4 },
  { id: 'corn', name: 'Кукуруза', seedPrice: 200, growSeconds: 7200, yieldCount: 58, sellPrice: 20, xp: 100, unlockLevel: 5 },
  { id: 'sunflower', name: 'Подсолнух', seedPrice: 350, growSeconds: 14400, yieldCount: 80, sellPrice: 30, xp: 180, unlockLevel: 6 },
  { id: 'pumpkin', name: 'Тыква', seedPrice: 700, growSeconds: 28800, yieldCount: 99, sellPrice: 50, xp: 300, unlockLevel: 7 },
  { id: 'watermelon', name: 'Арбуз', seedPrice: 1800, growSeconds: 86400, yieldCount: 100, sellPrice: 150, xp: 600, unlockLevel: 9 },
];

export const CHEAPEST_SEED_PRICE = Math.min(...CROPS.map((c) => c.seedPrice));

export const CROP_BY_ID = new Map(CROPS.map((c) => [c.id, c]));

export const TOTAL_PLOTS = 24;
export const START_PLOTS = 6;
export const START_COINS = 200;
export const PLOT_UNLOCK_PRICE = 500;
// A neighbour can steal this share of the crop in total, each thief takes a slice.
export const STEAL_MAX_SHARE = 0.5;
export const STEAL_SLICE = 0.1;
// Thefts that pay XP to one thief per 24 hours, so several rich friends cannot boost a newcomer.
export const STEAL_XP_PER_DAY = 20;

export const MAX_PENDING_REQUESTS = 20; // friend requests one player has sent and nobody answered yet
// Otherwise a player with 20 ignored requests could never invite anyone again.
export const REQUEST_EXPIRES = 14 * 24 * 3600;

export const DOG_PRICE = 1000;
export const DOG_UNLOCK_LEVEL = 3;
export const DOG_CATCH_CHANCE = 0.25;

// Each watering takes this share of the full growing time off.
export const WATER_SHARE = 0.1;
export const MAX_WATERINGS = 3;
// Waterings that pay XP to one helper per 24 hours; the rest still help the friend.
export const WATER_XP_PER_DAY = 20;

// Fixed texts only: with no free text there is nothing to moderate.
export const PHRASES = [
  { id: 'thanks', text: 'Спасибо!' },
  { id: 'hello', text: 'Привет, сосед!' },
  { id: 'nice', text: 'Красивая ферма!' },
  { id: 'thief', text: 'Ах ты вор!' },
  { id: 'revenge', text: 'Я ещё вернусь!' },
  { id: 'come', text: 'Заходи в гости!' },
  { id: 'water', text: 'Полей мои грядки!' },
  { id: 'sorry', text: 'Прости, не удержался!' },
];
export const PHRASES_PER_HOUR = 10; // to one friend

export const DAILY_COINS = [50, 75, 100, 150, 200, 250, 500];
export const DAILY_WAIT = 20 * 3600;
export const DAILY_STREAK_ENDS = 48 * 3600;

export function xpForLevel(level: number): number {
  return 50 * level * level;
}

export function levelForXp(xp: number): number {
  let level = 1;
  while (xp >= xpForLevel(level)) level++;
  return level;
}

export interface AnimalKind {
  id: string;
  name: string;
  price: number;
  produceSeconds: number;
  product: string;
  // Coins paid when the product is collected.
  value: number;
  xp: number;
  unlockLevel: number;
}

// Payback is about 3 collections for every animal, so none dominates.
export const ANIMALS: AnimalKind[] = [
  { id: 'chicken', name: 'Курица', price: 100, produceSeconds: 600, product: 'Яйца', value: 40, xp: 8, unlockLevel: 1 },
  { id: 'sheep', name: 'Овца', price: 400, produceSeconds: 1800, product: 'Шерсть', value: 140, xp: 25, unlockLevel: 3 },
  { id: 'cow', name: 'Корова', price: 900, produceSeconds: 3600, product: 'Молоко', value: 300, xp: 50, unlockLevel: 5 },
];

export const ANIMAL_BY_ID = new Map(ANIMALS.map((a) => [a.id, a]));
export const ANIMAL_SLOTS = 4;
