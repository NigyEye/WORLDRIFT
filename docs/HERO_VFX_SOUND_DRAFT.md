# Герои: VFX и SOUND — проектная постановка

Основа: `src/shared/HeroData.luau`, `src/shared/AspectData.luau`, `designme.md` прочитаны 8 декабря 2026. Ниже постановка, а не отчёт о готовых ассетах. Числа урона, маны, откатов и длительности состояний брать из серверных Config/*Data; документ их не меняет. Кастовые стадии и конец sceneTime определяют момент результата. Указанная длительность SFX — художественный ориентир для отдельного файла, не длительность способности.

## Общий договор синхронизации

- Подготовка звучит после CastAccepted. Release — выпуск оружия/снаряда. Основной удар/щит/лечение звучит и вспыхивает только на подтверждённом Impact/SkillImpact, ульта — в конце sceneTime. Не добавлять повторные damage/heal-события ради частиц.
- Каждый эффект разделять на startup, release, impact, sustain и end. Это отдельные файлы/эмиттеры, где применимо; цельный генерированный SFX нельзя произвольно растягивать вместе с темпом атаки.
- Короткий impact моносовместим, привязан к фактической цели; startup — к оружию/руке героя; массовый body допускает умеренную стереоширину, но низ остаётся в центре. Не зашивать панораму движения в one-shot: позиционирование делает сцена.
- Подробный хвост локального попадания гаснет обычно за 0,25–0,6 с; силуэт частицы не закрывает лицо, оружие и HP. Для духовного эха разрешён более длинный тихий хвост. Sustain и end удаляются при отмене/смерти/смене раунда; уже выпущенный снаряд живёт по серверному состоянию.
- На один Impact одна доминирующая транзиента. Дополнительные осколки тише и не создают очередь одинаковых звуков. Для каждой базовой атаки подготовить минимум три ненавязчивых варианта материала; выбор не меняет игровую механику.
- Промпты ниже заказывают оригинальный материал, не копирование аудио конкретного аниме/игры. Общий суффикс каждого SFX: **No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.** Для sustain отдельно: **Seamless loop, no intro, no ending, steady texture.**

## Махорага — `mahoraga`

**Материалы и палитра:** светлый панцирь, тёмная усиленная рука, слоновая кость и холодный янтарь; кольцо над головой и две отдельно парящие крылатые конструкции.

### Обычная атака

**VFX:** Магический путь: крыло раскрывает внутреннюю грань, на Release выпускает одну узкую пластину; на Impact она ломается о цель. Физический: диагональный удар тёмной рукой, локальная пыль. Духовный: тонкое эхо ладони сходится у цели без толчка.
**SOUND:** короткое раскрытие секций, направленный свист грани, сухой керамический контакт; физический вариант — низкий удар и каменная крошка; духовный — воздушный двойной щелчок. Художественная длина: 0,6–0,9 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A heavy adaptive guardian attack: articulated stone-metal wing opens, one sharp energy blade launches, then a focused ceramic impact and tiny debris. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q1 · Круг приспособления

**VFX:** Кольцо наклоняется, крылья оборачиваются вдоль внешнего силуэта; на SkillImpact тонкие пластины замыкают оболочку. Остаточный щит спокоен, без постоянной вспышки.
**SOUND:** раздвижение тяжёлых пластин → три сходящихся обертона → ясный щелчок замыкания; тихий sustain щита отдельным loop. Художественная длина: 0,9–1,3 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** Adaptive guardian shield activation: weighted articulated plates slide into a protective circle, resonant crystalline overtones converge into one precise locking click. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q2 · Ответная грань

**VFX:** Старт из успешного парирования. Одно крыло резко раскрывает грань к подтверждённой цели; на SkillImpact короткий разлом света, затем осколки гаснут. Не изображать стан.
**SOUND:** быстрый обратный храповик, узкий рассекатель воздуха, твёрдый единичный контакт. Художественная длина: 0,45–0,7 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** An immediate guardian riposte: a short reversing ratchet, one razor-thin magical wing blade slices forward, a crisp stone-glass impact with a restrained low punch. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Z · Замыкание колеса · wheel_closes

**VFX:** Подготовка по sceneTime из HeroData: кольцо увеличивается, крылья строят арку; щелчки учащаются. Ровно в конце катсцены кольцо фиксируется и смыкается защитный контур. Это защитное состояние, не массовый удар. Размер кольца и зазор согласовать с designme, ступни не скользят.
**SOUND:** раздельные щелчки храпового колеса → ускорение → низкий гул → металлическая фиксация; защитный sustain без ударов по врагам. Проверить существующий assets/audio/mahoraga_wheel_ult_v4.wav до новой генерации. Художественная длина: sceneTime + хвост 0,7 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A colossal adaptation wheel mechanism: distinct ratchet clicks progressively accelerate over a deep controlled hum, articulated wings unfold, ending in one powerful metallic alignment lock, protective rather than explosive. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Различия аспектов

`magical_wheel` — Магическое колесо: точные янтарные грани, звонкие щелчки; Q1/Q2 сохраняют названия. `physical_wheel` — Физическое колесо: **Круг тяжести / Ответный разлом**, тяжёлые сегменты снизу вверх, каменная пыль и низкий плотный контакт. `spiritual_wheel` — Духовное колесо: **Круг духа / Ответ души**, двойные полупрозрачные контуры и воздушное эхо. Не изображать физическую неуязвимость духовной ульты: её исключения определяются сервером. Кольцо вращается независимо, крылья не приклеены к спине. Рост от ударов и будущий усиленный ответ — пожелание автора, не завершённая механика; FX реагируют только на подтверждённые стаки/состояния.

## Охотник пепла — `ash_hunter`

**Материалы и палитра:** угольный капюшон, медь, тусклые красно-оранжевые угли; настоящее оружие — лук.

### Обычная атака

**VFX:** При замахе видны изгиб дуги и натяжение тетивы. Release отделяет настоящую стрелу; тонкий дым следует за наконечником. Impact — направленная искра и пепел, без большого огненного шара.
**SOUND:** кожа перчатки и натяжение дерева → сухой snap тетивы → короткий свист полёта → плотный наконечник. Художественная длина: 0,6–1,0 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A compact battle bow shot: leather grip tension, creaking bow limbs, sharp dry bowstring snap, fast arrow whistle, then a focused metal-tip impact with a tiny ember crackle. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q1 · Пепельная метка

**VFX:** Отличимый раскалённый наконечник, одна стрела. На Impact у цели появляется маленькая незамкнутая руна с делениями оставшихся усиленных попаданий; деления исчезают только по серверу.
**SOUND:** короткий ember ignition на подготовке, тетива, резкий контакт и низкий тон фиксации метки. Художественная длина: 0,8–1,2 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** An ember-marking arrow: brief coal ignition, taut bowstring release, precise piercing impact, a dark metallic confirmation chime and falling ash. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q2 · Обвал углей

**VFX:** Над линией врагов разлетаются несколько читаемых раскалённых осколков по отдельным целям. Вспышки локальные, землю не заливает непрозрачный огонь.
**SOUND:** крошение угля → несколько разнесённых свистов → одна согласованная группа попаданий; не каждый particle звучит отдельно. Художественная длина: 1,0–1,5 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A volley of glowing coal fragments: brittle charcoal breaks, several short descending whistles, clustered small impacts and dry ember fizz, no giant explosion. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Z · Пеплопад · ashfall

**VFX:** Стрела поднимается выше камеры, редкий пепел сгущается над вражеской линией. Финал sceneTime — короткое потемнение и знак разоружения у оружия врагов. Не добавлять массовый урон одним видом взрыва.
**SOUND:** нарастающий сухой ветер с пеплом, верхний свист и глухое осыпание; финальный короткий глухой звон статуса. Художественная длина: sceneTime + хвост 0,8 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A threatening ashfall ability: rising ash-laden wind and a distant ascending arrow whistle, ending in a heavy dry fall of cinders and a muted weapon-lock clang, not an explosion. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Различия аспектов

`ash_mark` — Пепельная метка: базовые следы физических стрел. `cinder_rite` — Обряд углей: Q1 **Запал углей** заряжает следующую атаку, а не помечает врага; уголь собирается вдоль лука и расходуется один раз. Q2 становится магическим: более тонкие световые связи между осколками. Отдельный SFX Q1: “A charcoal bow being primed for one charged shot: embers gather along the limbs, a restrained rising heat hiss, a crisp ready click; no arrow impact.”

## Дуэлянт бури — `storm_duelist`

**Материалы и палитра:** тёмная многослойная грозовая броня, голубой разряд в каналах, серебристая режущая кромка.

### Обычная атака

**VFX:** Узкая диагональная дуга следует точно за режущей кромкой клинка. На Impact небольшой бело-голубой излом; след исчезает до следующего замаха.
**SOUND:** свист стали → короткий металлический рез → один сухой электрический треск. Художественная длина: 0,35–0,6 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A fast storm duelist sword slash: focused steel whoosh, clean metallic cutting impact and one tight electrical crack, agile and precise. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q1 · Разгон грозы

**VFX:** Заряд идёт от нагрудника через плечо и руку к клинку. Узкий край остаётся заряженным до расходования/таймаута; попадания при активации нет.
**SOUND:** электрический ток по сегментам брони, нарастающий тон и короткий ready click. Художественная длина: 0,7–1,0 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** Electric power charging from armored chest through an arm into a sword, sequential small arcs, controlled rising voltage and a sharp ready click; no hit or explosion. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q2 · Рассекающий шквал

**VFX:** Широкий горизонтальный рез одной цели, сжатая дуга воздуха и короткий разряд на SkillImpact. Косметическое движение не меняет боевую точку.
**SOUND:** быстрый вдох воздуха → плотный режущий свист → сжатый thunder snap. Художественная длина: 0,6–0,9 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A powerful horizontal storm sword cut: compressed air rush, broad razor-sharp slash and a compact thunder snap at impact, with a fast clean decay. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Z · Разрез бури · tempest_cut

**VFX:** Клинок собирает крупную дугу; визуальное парение по designme. В конце sceneTime дуга проходит через вражескую линию и подтверждает массовый урон; не рисовать значок стана.
**SOUND:** заряд → высокий сухой разрез → один плотный громовой удар → быстрое воздушное рассеивание. Художественная длина: sceneTime + хвост 0,8 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A storm sword ultimate: accelerating electrical charge, a huge focused air-cut sweep, one powerful thunder strike at the climax and a short dissipating wind tail. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Различия аспектов

`storm_blade` — Штормовой клинок: физическая сталь и воздух. `lightning_core` — Ядро молнии: Q2 **Расходящийся разряд**, несколько тонких ветвей от кончика клинка к живым врагам, без ложного одиночного клинкового контакта. SFX: “A sword acting as a lightning conductor, one sharp electrical discharge branching into three distinct short crackles, controlled low thunder body, no continuous buzzing.”

## Железный страж — `iron_warden`

**Материалы и палитра:** матовая многослойная сталь, латунные крепления, тёмно-синяя ткань, тёплый свет гербов.

### Обычная атака

**VFX:** Реальный молот оставляет короткую пылевую дугу. Щит остаётся у корпуса. На Impact локальная стальная искра и небольшая каменная крошка.
**SOUND:** тяжёлые ремни → свист головки молота → низкий металл с коротким дребезгом пластин. Художественная длина: 0,6–0,9 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A heavy armored warden hammer strike: leather straps pull, a weighty short hammer whoosh, dense metal impact and brief armor plate rattle. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q1 · Стойка бастиона

**VFX:** Удар молотом по внутренней кромке щита запускает гербовые пластины у каждого живого союзника; щиты остаются спокойными.
**SOUND:** металл о металл, расходящийся низкий резонанс, мягкий отдельный lock на каждом щите. Художественная длина: 0,9–1,3 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A guardian shield formation: hammer taps a thick steel shield, a deep resonant pulse spreads outward, several small protective plate-lock clicks follow. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q2 · Железный натиск

**VFX:** Щит коротко подаётся вперёд; у оружия цели появляется знак разоружения. Нет отбрасывания/заморозки тела без такой механики.
**SOUND:** глухой толчок щита, сдавленный металл и один сломанный ритмический звон. Художественная длина: 0,5–0,8 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A close heavy shield bash: blunt padded-steel impact, compressed metal strain and one interrupted weapon clang, short and weighty, no bodily gore. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Z · Железный приговор · iron_verdict

**VFX:** Молот идёт вниз; на конце sceneTime низкая волна гербовых линий достигает оружия врагов. Разоружение, не ложный урон от огромного взрыва.
**SOUND:** низкий подъём массы → удар о землю → групповой металлический звон, затем оседающая пыль. Художественная длина: sceneTime + хвост 0,8 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** An iron warden judgment: heavy armor tension and raised hammer anticipation, a decisive grounded strike, a broad chorus of restrained weapon-lock clangs and settling stone dust. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Различия аспектов

`bastion` — Бастион: базовая защитная постановка. `war_march` — Военный марш: Q1 **Маршевый резонанс** заряжает молот для следующей атаки; не показывать щиты союзников. Каналы светятся изнутри металла, звук — удар основания молота, резонанс головки и ready click. SFX: “Hammer butt strikes stone, resonance travels into the hammer head, a restrained rising metallic hum locks into one charged-ready click; no team shield activation.”

## Бледный Странник — `pale_wanderer`

**Материалы и палитра:** бледное лицо, тёмно-винная мантия, серебряный клинок; энергия абстрактная, без натуралистичной крови.

### Обычная атака

**VFX:** Короткий изогнутый клинок оставляет тонкий бордовый след; на контакте маленькое обратное эхо к ладони, если подтверждён вампиризм.
**SOUND:** кожа/ткань, тонкий свист клинка, мягкий режущий контакт и тихий обратный вдох энергии. Художественная длина: 0,4–0,7 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A pale nocturnal duelist blade attack: soft cloak movement, thin curved-blade whoosh, precise dry impact and a subtle reverse breath of stolen energy, no gore. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q1 · Алый след

**VFX:** От ладони к клинку проходит винная нить; Impact создаёт след у цели и подтверждённое обратное течение к герою. Возврат не показывается до успешного результата.
**SOUND:** острый сухой контакт, короткий всасывающий тон, тёплый глухой pulse получения лечения. Художественная длина: 0,7–1,0 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A life-draining blade strike: elegant sharp slash, a brief inward suction tone and a soft warm recovery pulse, dark red magical energy, no wet gore. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q2 · Шаг сквозь сумрак

**VFX:** Силуэт становится полупрозрачным, отдельные края мантии запаздывают. Нет телепорта к другой цели; статус заканчивается по серверу.
**SOUND:** воздушный обратный sweep входа, почти тихий сумрачный loop, короткий выдох выхода отдельным файлом. Художественная длина: вход 0,45; выход 0,35 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A shadow-phase entry: soft reverse air sweep and fine spectral fabric shimmer, intimate and weightless, ending cleanly; no teleport impact. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Z · Бесконечная ночь · endless_night

**VFX:** Тонкая тёмная рамка закрывается вокруг оружия одной цели; локальное потемнение без чёрного всего экрана. Финал sceneTime запускает разоружение одной цели.
**SOUND:** спадающая воздушная нота, шорох ткани и один холодный колокольный lock. Художественная длина: sceneTime + хвост 0,8 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** An endless-night restraint: low descending airy tension, spectral cloth movement, a single cold restrained bell lock on one target, quiet ominous tail. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Различия аспектов

`blood_path` — Кровавый путь: физический клинок и винный возврат энергии. `dusk_path` — Путь сумрака: Q1 **Сумеречный укус** сжигает ману магией, поэтому синевато-винная искра схлопывается у цели без лечебного возврата. SFX: “A dusk-energy bite: short spectral snap, brittle blue-violet mana spark collapse and dry inward hiss; no healing pulse.”

## Жнец душ — `soul_reaper`

**Материалы и палитра:** тёмная коса, костяные/серебряные элементы, тонкое холодно-бирюзовое духовное эхо.

### Обычная атака

**VFX:** Лезвие косы оставляет прозрачную серповидную плоскость; у цели отделяется тонкий отпечаток, без разрыва тела.
**SOUND:** глубокий воздушный взмах, сухой серповой рез и два тихих стеклянных эха. Художественная длина: 0,6–0,9 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A spectral scythe swing: deep airy sweep, precise dry cutting impact and two faint glass-like soul echoes, no human voices or gore. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q1 · Клеймо души

**VFX:** На SkillImpact замыкается маленький знак в форме разомкнутого серпа; короткая линия проходит внутрь силуэта цели. Индикатор не обещает постоянный статус сверх механики.
**SOUND:** тонкая натяжка, резкий стеклянный щелчок клейма и низкий pulse. Художественная длина: 0,6–0,9 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A soul brand being struck: fine spectral tension, one sharp glassy seal click and a compact hollow low pulse, dry focused impact. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q2 · Сбор эха

**VFX:** Несколько мелких искр маны вырываются из цели и гаснут вдоль ребра косы. Не изображать лечение или постоянную кражу ресурса.
**SOUND:** короткие reverse зерна, треск хрупких искр и глухая полость. Художественная длина: 0,8–1,2 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** Mana echoes being consumed by a spectral scythe: small reverse grains converge, brittle sparks crackle and collapse into a hollow restrained thump, no healing sound. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Z · Жатва душ · harvest

**VFX:** За героем раскрывается крупный прозрачный серп, затем один проход через всю вражескую линию. В конце sceneTime массовый духовный контакт, отдельные эха по целям.
**SOUND:** низкое натяжение пространства, широкий scythe sweep, согласованный удар и рассыпающиеся стеклянные обертоны. Художественная длина: sceneTime + хвост 1,0 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A spectral soul harvest ultimate: deep spatial tension builds into one enormous scythe sweep, a synchronized hollow impact and scattered delicate glass overtones, no screams. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Различия аспектов

`harvest` — Жатва душ: духовный серп. `grave_chain` — Цепь могил: Q1 **Могильная цепь**, магические звенья фиксируются у оружия цели и обозначают разоружение, не физическую привязку тела. SFX: “Short heavy spectral chain flick, distinct individual links tighten, one metallic weapon-lock click, controlled magical low body; no prisoner voices.”

## Лотосная целительница — `lotus_healer`

**Материалы и палитра:** полупрозрачные розовые лепестки с жилками, серебристый лунный край, мягкое зелёное свечение подтверждённого лечения.

### Обычная атака

**VFX:** Ладонь направляет один компактный лепестковый импульс к врагу; лепесток виден силуэтом, без облака, скрывающего модель.
**SOUND:** мягкий шелест, лёгкий свист лепестка и небольшой сухой кристаллический контакт. Художественная длина: 0,5–0,8 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A focused lotus petal attack: delicate leaf rustle, a small airy petal whistle and a light dry crystalline impact, gentle but clearly an attack. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q1 · Лепестковый оберег

**VFX:** Силуэты цветов расходятся к союзникам; на SkillImpact полупрозрачные пластины лепестков собирают щиты. Это защита, не лечебный тик.
**SOUND:** шорох раскрывающегося бутона, несколько мягких стеклянных plate-lock, без восходящей фанфары. Художественная длина: 0,9–1,3 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** Lotus petal shields forming around allies: a soft bud-opening rustle, delicate layered glass petal clicks, warm restrained protective resonance, no healing pulse. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q2 · Тихое цветение

**VFX:** Отдельный цветок продолжает работу после возврата тела в стойку. Каждый подтверждённый лечебный тик раскрывает один лепесток/жилку у союзников. Один tick SFX, без повторного полного cast-звука.
**SOUND:** активация — бутон и воздух; тик — мягкий чистый pulse; конец — тихий листовой выдох. Художественная длина: cast 0,7; tick 0,2–0,35 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A single restorative lotus healing tick: soft warm bell-like pulse, tiny petal rustle and a short clean airy release; one gentle event, no melody. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Z · Лотосовый расцвет · lotus_bloom

**VFX:** Большой прозрачный лотос раскрывается ярусами; дуги идут только к живым союзникам. Финал sceneTime — один общий лечебный pulse; нет воскрешения или урона врагам.
**SOUND:** глубокое мягкое раскрытие, тонкие отдельные лепестковые звонки, один тёплый общий pulse. Художественная длина: sceneTime + хвост 1,0 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A grand lotus healing bloom: layered soft petal openings, delicate shimmering glass petals, one deep warm restorative pulse at the climax, peaceful clean decay, no choir. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Различия аспектов

`petal_bloom` — Лепестковое цветение: базовые щиты и периодические пульсы. `moon_priest` — Лунный обет: Q2 **Проблеск луны** даёт один немедленный командный pulse, серебристо-розовый диск, без последующих ложных тиков. SFX: “One immediate moonlit healing flash: a soft silver chime attack, warm rounded restorative body and a brief petal-air tail, no repeated pulses.”

## Связующий пустоты — `void_binder`

**Материалы и палитра:** сине-серые пластины, фиолетовые швы, тонкие геометрические кольца с пустым центром.

### Обычная атака

**VFX:** Ладонь выталкивает рамку; на Impact она сжимается у цели и гасит искру маны. Кольца предплечий не закрывают кисти.
**SOUND:** резиново-стеклянное натяжение, короткий геометрический click и сухое схлопывание. Художественная длина: 0,5–0,8 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A void-frame hand strike: taut glass-rubber spatial tension, a precise geometric click and a small dry mana-spark implosion, no explosion. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q1 · Узел бездны

**VFX:** Две тонкие дуги перекрещиваются у оружия цели, одна нить остаётся индикатором статуса. Не подвешивать модель и не показывать полный стан.
**SOUND:** две встречные воздушные линии, сухой узел и тонкий металлический lock. Художественная длина: 0,7–1,0 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** Two narrow void rings cross and tighten around a weapon: opposing air sweeps, a dry knot snap and a restrained metal lock click, no body crushing. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Q2 · Поглощение искры

**VFX:** Нить проводит маленькую искру цели через кольцо к ладони; на SkillImpact искра гаснет. Лечебного знака/потока HP нет.
**SOUND:** короткий pull, зернистая искра, глухое схлопывание в кольце. Художественная длина: 0,7–1,0 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** A tiny mana spark pulled through a void ring: short suction motion, fine granular electrical texture and a muted hollow collapse, no healing chime. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Z · Оковы пустоты · binding_void

**VFX:** Три кольца в разных плоскостях собираются вокруг одной цели и фиксируются у оружия в конце sceneTime. Финальная привязка следует фактической цели сервера; тело не сжимается.
**SOUND:** повороты трёх раздельных колец, низкое натяжение и один финальный многослойный lock. Художественная длина: sceneTime + хвост 0,9 с. Удар в центре, пространственное положение — у источника/цели; хвост не маскирует следующий важный сигнал.
**Промпт SFX:** Three large void rings slowly rotate in different planes, building deep spatial tension and ending in one layered precise weapon-binding lock, ominous but not explosive. No music, no vocals, no dialogue, no screams, no ambience bed. Dry isolated game sound effect, clean attack and clean tail, no clipping.

### Различия аспектов

`void_knot` — Узел пустоты: базовое вытягивание маны. `echo_binder` — Связь эха: Q2 **Эхо заслона** отправляет связи к союзникам и собирает щитовые пластины; не вытягивает ману врага. SFX: “Soft echo links fan outward to allies, separate geometric shield plates assemble with delicate precise clicks and a low protective hum; no suction or damage impact.”

## Нейтральные реакции каждого героя

Попадание: краткая локальная вспышка материала, без изменения позы сверх серверной реакции. Блок: тонкая направленная поверхность у оружия/руки, сухой contact-click. Успешное парирование: более ясная звенящая транзиента и короткая дуга отражения, отличимая от обычного блока. Контратака сама по себе не означает стан. Оглушение показывать только по реальному серверному статусу: короткие нарушенные вращения/приглушённый звон, не постоянная белая вспышка. Смерть: один выдох материала/оседание экипировки, отключение sustains; без повторного музыкального акцента при каждом исчезновении части модели.

**SFX-пакет для генерации вариаций:** “Three separate variations of a precise fantasy weapon parry: a tight metal contact, a short clear ring and a small directional air deflection. Distinct from a heavy damage hit. No music, no vocals, no dialogue, dry isolated game sound effects with silence between variations.”

## Статус и недостающие решения

Все описания VFX/SOUND — задания для производства и последующей проверки в бою/карточке героя. Наличие названия способности в коде не доказывает готовность её клипа, звука или эффекта. Полные варианты аспектов перечислены по текущему AspectData; третьи/четвёртые пути остальных героев не выдуманы. Огненный гонщик служил примером авторского подхода и не включён в текущий ростер. Перед импортом проверить реальное воспроизведение, масштабы, синхронизацию, отмену, доступность ассетов и несколько одновременных героев.
