"use strict";

const $ = id => document.getElementById(id);
const route = [
  ["home", "Первая поездка", "Выйдите на линию, заберите пассажира и довезите его до бара. В конце получите оплату и оценку.", "На линию"],
  ["offer", "Новый заказ", "Пассажир ждёт у Key Lento Mini-Mart. В игре на принятие заказа есть 15 секунд. В демо таймер стоит на паузе.", "Принять заказ"],
  ["pickup", "К пассажиру", "Следуйте по GPS к Key Lento Mini-Mart. Точка подачи отмечена на карте.", "Подъехать к пассажиру"],
  ["stop", "Вы на месте", "Вы в зоне подачи. Остановите машину и оставьте пассажиру место, чтобы подойти к двери.", "Остановиться"],
  ["board", "Посадка", "Дождитесь, пока пассажир сядет. Затем GPS покажет дорогу до The Rusty Anchor.", "Начать поездку"],
  ["drive", "В пути", "До зоны высадки осталось 40 метров. Езжайте плавно, чтобы сохранить высокую оценку.", "Подъехать к бару"],
  ["exit", "Высадка", "Остановитесь у The Rusty Anchor и дайте пассажиру выйти. После этого появится чек.", "Получить оплату"],
  ["receipt", "Поездка завершена", "", "Посмотреть доход"],
  ["income", "Доход за смену", "Нажмите на поездку в телефоне, чтобы снова открыть чек. В игре история хранит до 30 поездок текущей сессии.", "Открыть чек"],
  ["profile", "Профиль водителя", "Выберите тариф для следующего заказа или послушайте сигнал. Рейтинг в игре учитывает до 100 последних оценок.", "На главную"],
];
const steps = new Map(route.map(step => [step[0], step]));
const tripScreens = ["pickup", "stop", "board", "drive"];
const fares = { comfort: { name: "Комфорт", base: 32 }, economy: { name: "Эконом", base: 24 } };
const visited = [];
const zones = $("zones");
const options = $("options");
const picker = $("step");
const screen = $("screen");
const phone = $("phone");
const bell = $("bell");

let page = "home";
let sound = false;
let tariff = "comfort";
let rideTariff = tariff;
let paidTariff = null;
let lastOrder = false;
let screenVersion = 0;

function notify(message = "") {
  $("notice").textContent = message;
  $("notice").hidden = !message;
}

function ring() {
  bell.currentTime = 0;
  bell.play().catch(error => {
    if (error.name !== "AbortError") notify("Сигнал заказа не воспроизвёлся. Попробуйте ещё раз в профиле.");
  });
}

function toggleSound() {
  sound = !sound;
  if (!sound) bell.pause();
  $("audio").setAttribute("aria-pressed", String(sound));
  const toggle = zones.querySelector('[aria-label="Звук заказов"]');
  if (toggle) {
    toggle.setAttribute("aria-pressed", String(sound));
    toggle.classList.toggle("toggle-off", !sound);
  }
  notify(sound ? "Звук заказов включён." : "Звук заказов выключен.");
  if (sound && page === "offer") ring();
}

function go(target, { preview = false, back = false } = {}) {
  if (target === page) return;
  if (!back) visited.push(page);
  if (!back && (target === "offer" || (preview && [...tripScreens, "exit"].includes(target)))) {
    rideTariff = tariff;
    lastOrder = false;
  }
  if (target === "receipt" && ((!back && page === "exit") || !paidTariff)) paidTariff = rideTariff;
  bell.pause();
  notify();
  page = target;
  render();
  if (page === "offer" && sound) ring();
}

function previous() {
  if (visited.length) go(visited.pop(), { back: true });
}

function restart() {
  visited.length = 0;
  paidTariff = null;
  rideTariff = tariff;
  lastOrder = false;
  page = "home";
  bell.pause();
  render();
  notify("Демо начато заново.");
}

function cancelOrder(message = "Заказ отменён. Можно выйти на линию снова.") {
  visited.length = 0;
  lastOrder = false;
  page = "home";
  bell.pause();
  render();
  notify(message);
}

function primaryAction() {
  const following = route[route.findIndex(step => step[0] === page) + 1]?.[0];
  if (page === "income") go(paidTariff ? "receipt" : "offer");
  else if (page === "profile" || (page === "receipt" && lastOrder)) go("home");
  else go(following);
}

function button(label, action, pressed) {
  const control = document.createElement("button");
  control.type = "button";
  control.setAttribute("aria-label", label);
  if (pressed !== undefined) control.setAttribute("aria-pressed", String(pressed));
  control.addEventListener("click", () => action());
  return control;
}

function option(label, action, pressed) {
  const control = button(label, action, pressed);
  control.textContent = label;
  options.append(control);
}

function zone(label, [x, y, width, height], action, pressed, toggle) {
  const control = button(label, action, pressed);
  Object.assign(control.style, {
    left: x / 4.1 + "%", top: y / 8.38 + "%",
    width: width / 4.1 + "%", height: height / 8.38 + "%",
  });
  if (toggle) {
    const [left, top, toggleWidth, toggleHeight, className] = toggle;
    control.classList.toggle(className, className === "toggle-on" ? pressed : !pressed);
    control.style.setProperty("--toggle-left", left / width * 100 + "%");
    control.style.setProperty("--toggle-top", top / height * 100 + "%");
    control.style.setProperty("--toggle-width", toggleWidth / width * 100 + "%");
    control.style.setProperty("--toggle-height", toggleHeight / height * 100 + "%");
  }
  zones.append(control);
}

function changeTariff(nextTariff) {
  tariff = nextTariff;
  render();
  notify("Тариф следующего заказа — «" + fares[tariff].name + "».");
}

function toggleLastOrder() {
  lastOrder = !lastOrder;
  render();
  notify(lastOrder ? "После чека вернётесь на главную." : "После чека можно открыть доход за смену.");
}

function drawOptions() {
  options.replaceChildren();
  if (page === "offer") {
    option("Пропустить заказ", () => cancelOrder("Заказ пропущен. Можно выйти на линию снова."));
  } else if (tripScreens.includes(page)) {
    option("Отменить заказ", cancelOrder);
  } else if (page === "receipt" && lastOrder) {
    option("Посмотреть доход", () => go("income"));
  } else if (page === "profile") {
    for (const id of ["economy", "comfort"]) {
      const fare = fares[id];
      option(fare.name + " · $" + fare.base, () => changeTariff(id), tariff === id);
    }
    option("Прослушать сигнал", ring);
  }
  options.hidden = !options.childElementCount;
}

function drawZones(action) {
  zones.replaceChildren();
  if (page === "home") {
    zone(action, [98, 527, 214, 89], primaryAction);
    zone("Открыть доход за смену", [163, 76, 151, 73], () => go("income"));
    zone("Открыть профиль водителя", [314, 76, 69, 73], () => go("profile"));
  } else if (page === "offer") {
    zone(action, [24, 714, 362, 86], primaryAction);
  } else if (tripScreens.includes(page)) {
    zone(action, [28, 677, 354, 72], primaryAction);
    zone("Отменить заказ", [70, 752, 270, 56], cancelOrder);
    zone("Последний заказ", [30, 610, 351, 65], toggleLastOrder, lastOrder, [294, 17, 54, 32, "toggle-on"]);
  } else if (page === "exit") {
    zone(action, [28, 677, 354, 72], primaryAction);
  } else if (page === "receipt") {
    zone("На главную", [25, 713, 360, 79], () => go("home"));
  } else if (page === "income" && paidTariff) {
    zone(action, [25, 384, 360, 94], primaryAction);
  } else if (page === "profile") {
    ["economy", "comfort"].forEach((id, i) => {
      const fare = fares[id];
      zone(fare.name + " · $" + fare.base, [44 + i * 161, 292, 161, 65], () => changeTariff(id), tariff === id);
    });
    zone("Звук заказов", [43, 493, 324, 64], toggleSound, sound, [263, 24, 54, 32, "toggle-off"]);
    zone("Прослушать сигнал", [43, 563, 324, 64], ring);
  }
  if (["home", "income", "profile"].includes(page)) {
    ["Главная", "Доход", "Профиль"].forEach((label, i) => {
      const target = ["home", "income", "profile"][i];
      if (page !== target) zone(label, [20 + 123 * i, 721, 122, 85], () => go(target));
    });
  }
}

function getFrame() {
  if (page === "home" || page === "income") {
    if (!paidTariff) return page === "home" ? "home" : "empty";
    return (paidTariff === "economy" ? "eco-" : "") + (page === "home" ? "paid" : "income");
  }
  const frameTariff = page === "profile" ? tariff : page === "receipt" ? paidTariff : rideTariff;
  const frame = page === "profile" && !paidTariff ? "new" : page;
  return (frameTariff === "economy" ? "eco-" : "") + frame;
}

async function drawScreen(title, action) {
  const src = "img/" + getFrame() + ".png";
  const version = ++screenVersion;
  const message = $("screen-message");
  phone.setAttribute("aria-busy", "true");
  zones.hidden = true;
  message.hidden = true;
  try {
    if (screen.getAttribute("src") !== src || !screen.naturalWidth) {
      const image = new Image();
      image.src = src;
      await image.decode();
      if (version !== screenVersion) return;
      screen.src = src;
    }
    screen.alt = title + " на экране Yandaxi";
    screen.style.visibility = "";
    zones.hidden = false;
    drawZones(action);
  } catch {
    if (version !== screenVersion) return;
    screen.style.visibility = "hidden";
    message.textContent = "Экран не загрузился. Перейдите к другому экрану или продолжите кнопкой демо.";
    message.hidden = false;
  } finally {
    if (version === screenVersion) phone.removeAttribute("aria-busy");
  }
}

function render() {
  const [, title, description, defaultAction] = steps.get(page);
  let copy = description;
  let action = defaultAction;
  if (page === "receipt") {
    copy = "Пассажир поставил пять звёзд и оставил $2 чаевых. Всего за поездку начислено $" + (fares[paidTariff].base + 2) + ".";
    if (lastOrder) action = "На главную";
  } else if (page === "income" && !paidTariff) {
    copy = "Поездок пока нет. Выйдите на линию, чтобы выполнить первый заказ.";
    action = "На линию";
  }
  const focus = document.activeElement;
  const focusGroup = focus.parentElement === options ? options : focus.parentElement === zones ? zones : null;
  const focusLabel = focus.getAttribute("aria-label");
  $("title").textContent = title;
  $("copy").textContent = copy;
  $("action").textContent = action;
  $("prev").disabled = !visited.length;
  picker.value = page;
  const shownTariff = page === "receipt" ? paidTariff
    : ["offer", ...tripScreens, "exit"].includes(page) ? rideTariff : tariff;
  $("tariff").textContent = fares[shownTariff].name + " · $" + fares[shownTariff].base;
  $("tariff").hidden = page === "income";
  drawOptions();
  const restoreFocus = () => {
    if (focusGroup && document.activeElement === document.body) {
      const replacement = !focusGroup.hidden && [...focusGroup.children].find(control => control.getAttribute("aria-label") === focusLabel);
      (replacement || $("next")).focus({ preventScroll: true });
    }
  };
  if (focusGroup === options) restoreFocus();
  drawScreen(title, action).then(restoreFocus);
}

route.forEach(([id, title]) => picker.add(new Option(title, id)));
picker.addEventListener("change", () => go(picker.value, { preview: true }));
$("next").addEventListener("click", primaryAction);
$("prev").addEventListener("click", previous);
$("restart").addEventListener("click", restart);
$("audio").addEventListener("click", toggleSound);
document.addEventListener("keydown", event => {
  if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey || event.target.closest("select")) return;
  if (event.key === "ArrowRight") primaryAction();
  else if (event.key === "ArrowLeft") previous();
  else return;
  event.preventDefault();
});

$("controls").hidden = false;
render();
