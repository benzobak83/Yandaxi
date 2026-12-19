# Yandaxi Taxi 0.4.6-beta.1 · Городские заказы / City fares

**Русский** · [English](#english)

Теперь перед выездом видно, сколько ехать за пассажиром, сколько везти его до цели и сколько вы получите за поездку. Можно дождаться высокого спроса, взять срочный заказ или выйти на линию на мотоцикле.

## Что изменилось с 0.4.5-beta.2

### Заказы и заработок

| Что видит водитель | Как это работает |
|---|---|
| Два расстояния | В телефоне и на карточке справа внизу подача отделена от пути с клиентом. В цену за километры входит только путь с пассажиром. Появились дальние заказы. |
| Спрос ×1,5, ×2 или ×3 | На спрос влияют район подачи, утренний и вечерний часы пик и дождь. Загруженные районы меняются каждые два игровых часа. Надбавка уже в цене. |
| «Эконом» и «Комфорт» | При известном пути цена зависит от километража и рейтинга водителя. «Комфорт» добавляет 20%. На части машин доступен только «Эконом». |
| Имя и отметка «Постоянный» | Мод запоминает до шести клиентов после оплаченных поездок на 4–5 звёзд. При следующей хорошей поездке они чаще дают чаевые. |
| Чаевые и отзывы | Сверх цены можно получить $1–10. В чеке и разделе «Доход» пассажир может похвалить водителя или объяснить, что ему не понравилось. |

Например, при поездке на 2 км в «Экономе» с коэффициентом рейтинга ×1 и спросом ×2 вы увидите **$64**. Чаевые прибавятся после высадки.

### Срочные поездки

Нажмите **Q / ←** до принятия, чтобы снять срочность и оставить заказ. Если согласитесь ехать на время, отсчёт начнётся после посадки. Таймер виден и с убранным телефоном.

- Успейте остановиться у цели и завершите поездку, чтобы получить **5 звёзд** и благодарность за пунктуальность. Если клиент оставит чаевые, их сумма умножится в 3–10 раз, максимум до **$100**.
- При опоздании цена сохраняется. На оценку могут повлиять повреждения. Скорость и резкие повороты в срочном рейсе звёзд не снимают.

### Подача, посадка и вождение

- **Мототакси и двухместные машины.** Нужно свободное пассажирское место. К мотоциклу можно подойти с любой стороны. В купе мод повторно проверяет место, если игра вернула противоречивые данные.
- **Пассажиры на пустых улицах.** Для заказа выбирается одна из восьми моделей с одеждой. Мод проверяет обе стороны улицы, видимость и пеший путь. Если вся площадка в кадре, слегка поверните камеру. Прохожие остаются на своих местах.
- **Сначала рядом с водителем.** Остановитесь в пределах 16 м от точки и оставьте проход к передней пассажирской двери. Если вход перекрыт или место заняли, тот же клиент попробует другое свободное место. На всю посадку, включая замену пассажира, есть 30 секунд с первой остановки. Затем заказ отменяется без оплаты.
- **Реакции в пути.** После посадки пассажир здоровается голосом. Случайные разговоры убраны. В обычной поездке новые повреждения, заносы, резкие повороты и скорость выше 120 км/ч в течение трёх секунд могут снизить оценку. Постепенный износ повреждённого двигателя реже вызывает ложные жалобы.
- **Поиск и GPS.** Диспетчер старается избегать недавних маршрутов в обоих направлениях. Если расчёт дороги не удался, можно получить заказ с примерным расстоянием до клиента. Знак `~` отмечает оценку.

### С убранным телефоном

Справа вверху на четыре секунды появляется мини-чек с оплатой, чаевыми, звёздами и общим рейтингом. Следующее предложение видно одновременно внизу. Короткие уведомления объясняют отмену, уход с линии, затруднения при посадке и истечение срока срочного заказа. Чек имеет приоритет. Управление с внешнего телефона удалено.

## Первая смена и настройки

1. В свободном режиме без миссий и розыска откройте жёлтую иконку Yandaxi Taxi и нажмите **«На линию»**. В каталоге 362 точки. На ответ есть 15 секунд. **Enter / A / ×** принимает заказ, **Delete / X / □** пропускает его.
2. Следуйте по GPS к жёлтой стрелке. После посадки маршрут переключится на адрес высадки. **Backspace / B / ○** убирает телефон. Чтобы отменить рейс, дважды нажмите **Delete / X / □** в приложении.
3. Остановитесь у цели и дождитесь выхода пассажира. После подтверждённой оплаты поиск возобновится сам. Чтобы уйти с линии, в приложении нажмите **Enter / A / ×** на чеке или **Delete / X / □** во время поиска.
4. С главного экрана **Q / ←** открывает «Доход» с последними 30 оплаченными поездками за сессию. **E / →** открывает профиль. Здесь можно выбрать тариф, включить или выключить звук заказа и прослушать его. Рейтинг учитывает до 100 последних оценок и сохраняется между сессиями.

Если экран игрового телефона недоступен, приложение откроется в компактном виде. Подсказки меняются при переключении между клавиатурой и геймпадом. Для своего сигнала замените `scripts/media/yandaxi/order.wav` на WAV PCM, 16 бит, моно, 44,1 кГц.

В профиле нажмите **Q + E** или **↑** на крестовине. Дальние поездки, расчёт цены по пути и рейтингу, ограничения по машине и срочные заказы по умолчанию включены. В меню можно менять режим, срочность, спрос и появление постоянных клиентов до конца сессии. **Q / E** или **← / →** выбирают строку, **Enter / A** меняет значение, **Delete / X** сбрасывает настройки.

**Ограничения беты.** Расстояния приблизительные. Если нет надёжного замера пути или эксперименты выключены, действуют $24 за «Эконом» и $32 за «Комфорт» с поправкой на спрос, без таймера. Начало миссии прерывает заказ без оплаты. Если зачисление не подтверждено, проверьте BuckMe и наличные. Повторного платежа не будет.

Есть сообщения о потере пассажира в пути у Мозеса. Причина пока неизвестна. Если это повторится, в [сообщении об ошибке](https://github.com/benzobak83/Yandaxi/issues/new/choose) укажите маршрут и модель машины. Из `vise.log` приложите только строки `[Yandaxi] ride` без личных данных.

## Установка и обновление

**Сделайте отдельное сохранение.** Поездки изменяют баланс персонажа. Нужны Windows x64, одиночная GTA VI 1.0.2.1, VODKA и [VISE 0.9.0 с Luau](https://github.com/letilav0/VISE/releases/tag/v0.9.0). Оставьте `game_tick = frame` в разделе `[vise]` файла `vise.ini`.

Закройте игру, распакуйте **Yandaxi-0.4.6-beta.1.zip** в отдельную папку, запустите **Install.cmd**, выберите язык и укажите `vodka.exe`. Установщик включает оверлей, сохраняет копию изменяемого `vise.ini`, рейтинг и ваш `order.wav`. Для смены языка запустите установщик ещё раз.

---

## English

See how far you’ll drive to pick someone up, how far they’re going and what the trip pays before you accept. Catch the evening rush, take a timed request or go online on a motorcycle.

### What’s new since 0.4.5-beta.2

| On the offer | What it means |
|---|---|
| Two distances | The phone and driving card show pickup and passenger distances separately. Only the passenger leg counts toward distance pricing. Longer trips are now available. |
| Demand ×1.5, ×2 or ×3 | Pickup district, morning and evening peaks, and rain can raise the fare. Busy districts rotate every two in-game hours. The quote includes the increase. |
| Economy and Comfort | With a measured route, distance and driver rating affect the fare. Comfort adds 20%. Some vehicles qualify for Economy only. |
| Names and regulars | After confirmed payment on a four- or five-star trip, the app remembers up to six customers. Regulars are more likely to tip on another good ride. |
| Tips and reviews | Passengers can add $1–10 and leave praise or a complaint on the receipt and in Earnings. |

For example, a 2 km Economy trip with a ×1 rating factor and ×2 demand pays **$64** before tips.

**Rush orders.** Press **Q / Left** before accepting to keep the fare without the deadline. The timer starts after boarding and stays visible with the phone stowed. Stop at the destination on time and complete the trip for **five stars** and a thank-you. Any tip is multiplied by 3–10, up to **$100**. If you’re late, the fare stands and damage can affect your rating. Speed and sharp turns cost no stars on rush trips.

**Pickup and driving**

- Motorcycles with a free pillion seat work from either side. Two-seaters get an extra seat check when the game reports conflicting occupancy.
- The app prepares a dedicated passenger from eight civilian models with outfits, even on empty streets. It checks both sides of the street, walking access and camera visibility. Turn the camera slightly if you can see the entire pickup area.
- Stop within 16 m and leave the front passenger door clear. If entry fails or someone takes the seat, the customer tries another free seat. Boarding, retries and replacements share 30 seconds from the first stop. A timeout cancels the order without payment.
- Riders greet you by voice once seated. Random chatter is gone. On ordinary rides, new damage, skids, hard turns and three seconds above 120 km/h can cost stars. Gradual engine wear is less likely to trigger false complaints.
- Dispatch avoids recent routes in either direction when possible. A failed route calculation can still yield an offer with an estimated pickup distance marked `~`.

**With the phone stowed.** A four-second receipt at the top right shows payment, tip, trip stars and driver rating while the next offer appears below. Brief notices explain cancellations, automatic offline status, blocked pickups and missed deadlines. Receipts take priority. External phone controls have been removed.

### Your first shift

1. In free roam, finish missions and lose any wanted level. Open the yellow Yandaxi Taxi icon and select **Go online**. There are 362 stops and 15 seconds to respond. Press **Enter / A / ×** to accept or **Delete / X / □** to skip.
2. Follow GPS to the yellow arrow. Once the passenger boards, GPS switches to the destination. Press **Backspace / B / ○** to stow the phone. To cancel, press **Delete / X / □** twice in the app.
3. Stop at the destination and wait for the passenger to exit. Search resumes after confirmed payment. To go offline, press **Enter / A / ×** on the receipt or **Delete / X / □** during search in the app.
4. From Home, **Q / Left** opens Earnings with up to 30 paid rides this session. **E / Right** opens Profile to choose a class and toggle or preview the alert sound. Your last 100 ratings carry over between sessions.

The app switches to a compact view when the phone display is unavailable. Prompts follow your keyboard or controller. For a custom alert, replace `scripts/media/yandaxi/order.wav` with a 16-bit mono PCM WAV at 44.1 kHz.

**Session settings.** In Profile press **Q + E** or **D-pad Up**. Long trips, distance and rating pricing, vehicle restrictions and rush orders start enabled. Adjust the experimental mode, urgency, demand or regulars with **Q / E** or **Left / Right** to select, **Enter / A** to change and **Delete / X** to reset.

**Beta limitations.** Distances are approximate. Without a reliable route measurement or with experiments off, Economy pays $24 and Comfort $32, adjusted for demand, without a timer. Starting a mission ends the order without payment. If payment is unconfirmed, check BuckMe and cash. The app won’t retry a payment.

Players have reported losing a passenger while driving past Moses. The cause is still unknown. If this happens, [report the route and vehicle](https://github.com/benzobak83/Yandaxi/issues/new/choose). Include only the `[Yandaxi] ride` lines from `vise.log` with personal information removed.

### Install or update

**Make a separate save first.** Fares change your character’s balance. Use Windows x64, single-player GTA VI 1.0.2.1, VODKA and [VISE 0.9.0 with Luau](https://github.com/letilav0/VISE/releases/tag/v0.9.0). Keep `game_tick = frame` under `[vise]` in `vise.ini`.

Close the game, extract **Yandaxi-0.4.6-beta.1.zip** to a separate folder, run **Install.cmd**, choose your language and select `vodka.exe`. The installer enables the overlay, backs up `vise.ini` before editing it and keeps your rating and custom `order.wav`. Run it again to switch languages.
