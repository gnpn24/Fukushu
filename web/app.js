(() => {
  "use strict";

  const STORAGE_KEY = "fukushu-pwa-state-v1";
  const REVIEW_INTERVALS = [1, 3, 7, 14, 30, 90];
  const VALID_VIEWS = ["today", "records", "timer", "profile"];
  const TAG_COLORS = {
    indigo: "#4756d8",
    mint: "#51b79d",
    orange: "#f39b63",
    rose: "#dd6b8b",
    sky: "#4698d8",
    violet: "#8967cf"
  };

  const app = document.querySelector("#app");
  const toastElement = document.querySelector("#toast");
  const params = new URLSearchParams(location.search);

  let state = loadState();
  let currentView = VALID_VIEWS.includes(params.get("view")) ? params.get("view") : "today";
  let initialAction = params.get("action");
  let activeModal = null;
  let recordsFilter = "all";
  let recordsSearch = "";
  let pendingPhotoData = null;
  let deferredInstallPrompt = null;
  let installBannerDismissed = false;
  let timerTicker = null;
  let toastTimer = null;

  function defaultState() {
    return {
      version: 1,
      onboarded: false,
      items: [],
      reviews: [],
      sessions: [],
      plans: [],
      materials: [],
      activeTimer: null,
      settings: {
        reminderEnabled: false,
        lastReminderDate: null
      }
    };
  }

  function loadState() {
    try {
      const parsed = JSON.parse(localStorage.getItem(STORAGE_KEY));
      if (!parsed || typeof parsed !== "object") return defaultState();
      return {
        ...defaultState(),
        ...parsed,
        items: Array.isArray(parsed.items) ? parsed.items : [],
        reviews: Array.isArray(parsed.reviews) ? parsed.reviews : [],
        sessions: Array.isArray(parsed.sessions) ? parsed.sessions : [],
        plans: Array.isArray(parsed.plans) ? parsed.plans : [],
        materials: Array.isArray(parsed.materials) ? parsed.materials : [],
        settings: { ...defaultState().settings, ...(parsed.settings || {}) }
      };
    } catch (error) {
      console.warn("保存データを読み込めませんでした", error);
      return defaultState();
    }
  }

  function saveState() {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
      return true;
    } catch (error) {
      showToast("保存容量が足りません。写真を減らすか、バックアップしてください。", 4200);
      return false;
    }
  }

  function uid() {
    return crypto.randomUUID?.() || `${Date.now()}-${Math.random().toString(16).slice(2)}`;
  }

  function escapeHTML(value) {
    return String(value ?? "")
      .replaceAll("&", "&amp;")
      .replaceAll("<", "&lt;")
      .replaceAll(">", "&gt;")
      .replaceAll('"', "&quot;")
      .replaceAll("'", "&#039;");
  }

  function trimmed(value) {
    const result = String(value ?? "").trim();
    return result || null;
  }

  function localDateKey(date = new Date()) {
    const year = date.getFullYear();
    const month = String(date.getMonth() + 1).padStart(2, "0");
    const day = String(date.getDate()).padStart(2, "0");
    return `${year}-${month}-${day}`;
  }

  function dateFromKey(value) {
    if (value instanceof Date) return value;
    const match = String(value ?? "").match(/(\d{4})[-/]?(\d{1,2})[-/]?(\d{1,2})/);
    if (!match) return null;
    return new Date(Number(match[1]), Number(match[2]) - 1, Number(match[3]), 12, 0, 0, 0);
  }

  function dayStart(date = new Date()) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate(), 0, 0, 0, 0);
  }

  function addDays(value, days) {
    const date = value instanceof Date ? new Date(value) : (dateFromKey(value) || new Date(value));
    const result = dayStart(date);
    result.setDate(result.getDate() + days);
    return result.toISOString();
  }

  function startOfWeek(value = new Date()) {
    const date = dayStart(value instanceof Date ? value : (dateFromKey(value) || new Date(value)));
    const weekday = date.getDay();
    const distance = weekday === 0 ? -6 : 1 - weekday;
    date.setDate(date.getDate() + distance);
    return date;
  }

  function endOfWeek(value = new Date()) {
    const date = startOfWeek(value);
    date.setDate(date.getDate() + 6);
    return date;
  }

  function isSameDay(a, b) {
    return localDateKey(new Date(a)) === localDateKey(new Date(b));
  }

  function isDue(item) {
    return !item.isArchived && item.nextReviewAt && new Date(item.nextReviewAt) <= new Date();
  }

  function formatMonthDay(value) {
    const date = value instanceof Date ? value : new Date(value);
    if (Number.isNaN(date.getTime())) return "";
    return new Intl.DateTimeFormat("ja-JP", { month: "numeric", day: "numeric" }).format(date);
  }

  function formatFullDate(value = new Date()) {
    const date = value instanceof Date ? value : new Date(value);
    return new Intl.DateTimeFormat("ja-JP", {
      month: "numeric",
      day: "numeric",
      weekday: "long"
    }).format(date);
  }

  function formatDuration(seconds) {
    const minutes = Math.max(0, Math.floor(Number(seconds || 0) / 60));
    if (minutes < 60) return `${minutes}分`;
    const hours = Math.floor(minutes / 60);
    const rest = minutes % 60;
    return rest ? `${hours}時間${rest}分` : `${hours}時間`;
  }

  function formatTimer(seconds) {
    const value = Math.max(0, Math.floor(seconds));
    const hours = Math.floor(value / 3600);
    const minutes = Math.floor((value % 3600) / 60);
    const rest = value % 60;
    return hours > 0
      ? `${String(hours).padStart(2, "0")}:${String(minutes).padStart(2, "0")}:${String(rest).padStart(2, "0")}`
      : `${String(minutes).padStart(2, "0")}:${String(rest).padStart(2, "0")}`;
  }

  function sourceInfo(type) {
    return {
      quick: ["✦", "かんたん"],
      word: ["あ", "単語"],
      book: ["▤", "教材・本"],
      web: ["↗", "Web"],
      photo: ["▧", "写真"],
      timeOnly: ["◷", "時間だけ"]
    }[type] || ["✦", "かんたん"];
  }

  function itemTitle(item) {
    return trimmed(item.title) || trimmed(item.word) || trimmed(item.bookTitle) || "勉強の記録";
  }

  function itemPreview(item) {
    if (trimmed(item.meaning)) return item.meaning;
    if (trimmed(item.memo)) return item.memo;
    if (item.pageFrom || item.pageTo) {
      if (item.pageFrom && item.pageTo) return `P.${item.pageFrom}〜${item.pageTo}`;
      if (item.pageFrom) return `P.${item.pageFrom}`;
      return `〜P.${item.pageTo}`;
    }
    if (trimmed(item.originalText)) return item.originalText;
    if (trimmed(item.sourceURL)) return item.sourceURL;
    return `${formatMonthDay(item.studiedAt)}に勉強`;
  }

  function tagStyle(colorName) {
    return `--tag-color:${TAG_COLORS[colorName] || TAG_COLORS.indigo}`;
  }

  function studyTag(name, color) {
    if (!trimmed(name)) return "";
    return `<span class="tag" style="${tagStyle(color)}">${escapeHTML(name)}</span>`;
  }

  function showToast(message, duration = 2300) {
    clearTimeout(toastTimer);
    toastElement.textContent = message;
    toastElement.classList.add("show");
    toastTimer = setTimeout(() => toastElement.classList.remove("show"), duration);
  }

  function greeting() {
    const hour = new Date().getHours();
    if (hour >= 5 && hour < 11) return "おはようございます";
    if (hour < 18) return "こんにちは";
    return "おつかれさまです";
  }

  function reviewDateText(item) {
    if (!item.nextReviewAt) return "復習完了";
    const date = new Date(item.nextReviewAt);
    const today = dayStart();
    if (date <= new Date()) return "今日が復習日";
    if (date < today) return "復習待ち";
    return `次回 ${formatMonthDay(date)}`;
  }

  function sessionsInRange(start, end) {
    return state.sessions.filter(session => {
      const date = new Date(session.startedAt);
      return date >= start && date < end;
    });
  }

  function durationInRange(start, end) {
    return sessionsInRange(start, end).reduce((sum, session) => sum + Number(session.durationSeconds || 0), 0);
  }

  function todaySeconds() {
    const start = dayStart();
    const end = new Date(start);
    end.setDate(end.getDate() + 1);
    return durationInRange(start, end);
  }

  function weekSeconds() {
    const start = startOfWeek();
    const end = new Date(start);
    end.setDate(end.getDate() + 7);
    return durationInRange(start, end);
  }

  function monthSeconds() {
    const now = new Date();
    const start = new Date(now.getFullYear(), now.getMonth(), 1);
    const end = new Date(now.getFullYear(), now.getMonth() + 1, 1);
    return durationInRange(start, end);
  }

  function totalSeconds() {
    return state.sessions.reduce((sum, session) => sum + Number(session.durationSeconds || 0), 0);
  }

  function distinctStudyDays(start, end) {
    const keys = new Set();
    state.sessions.forEach(session => {
      const date = new Date(session.startedAt);
      if (date >= start && date < end && Number(session.durationSeconds || 0) > 0) keys.add(localDateKey(date));
    });
    state.items.forEach(item => {
      const date = new Date(item.studiedAt);
      if (date >= start && date < end) keys.add(localDateKey(date));
    });
    return keys.size;
  }

  function currentStreak() {
    const keys = new Set([
      ...state.sessions.filter(session => session.durationSeconds > 0).map(session => localDateKey(new Date(session.startedAt))),
      ...state.items.map(item => localDateKey(new Date(item.studiedAt)))
    ]);
    let cursor = dayStart();
    if (!keys.has(localDateKey(cursor))) cursor.setDate(cursor.getDate() - 1);
    let streak = 0;
    while (keys.has(localDateKey(cursor))) {
      streak += 1;
      cursor.setDate(cursor.getDate() - 1);
    }
    return streak;
  }

  function reviewsToday() {
    return state.reviews.filter(history => isSameDay(history.reviewedAt, new Date())).length;
  }

  function render() {
    clearInterval(timerTicker);
    timerTicker = null;
    document.body.style.overflow = activeModal ? "hidden" : "";

    if (!state.onboarded) {
      app.innerHTML = renderOnboarding() + renderModal();
      return;
    }

    app.innerHTML = renderShell();
    if (activeModal?.type === "add") syncAddSourceGroups();
    if (currentView === "timer" || state.activeTimer) startTimerTicker();

    if (initialAction === "add") {
      initialAction = null;
      history.replaceState({}, "", location.pathname);
      activeModal = { type: "add" };
      render();
    }
  }

  function renderOnboarding() {
    return `
      <main class="onboarding">
        <div class="onboarding-scroll">
          <div class="brand-row">
            <img class="brand-icon" src="icons/icon-192.png" alt="">
            <strong>復習</strong>
            <span class="welcome-pill">はじめまして</span>
          </div>

          <section class="onboarding-copy">
            <h1 class="title-lg">勉強したら、<br>入れておくだけ。</h1>
            <p class="subcopy">忘れる前に、思い出す。</p>
            <p class="body-copy">きれいなノートも、細かな計画もいりません。覚えておきたいことを残すと、復習する頃をアプリがそっと教えます。</p>
          </section>

          ${renderRhythmCard()}

          <section class="card" style="margin-top:18px">
            <h2 style="font-size:1rem">やることは、これだけ</h2>
            <div class="simple-flow">
              <div class="flow-step"><span>＋</span><span>残す</span></div>
              <span class="rhythm-arrow">›</span>
              <div class="flow-step"><span>▤</span><span>思い出す</span></div>
              <span class="rhythm-arrow">›</span>
              <div class="flow-step"><span>✓</span><span>3択で答える</span></div>
            </div>
          </section>

          <p class="caption" style="margin:17px 3px 0;color:var(--mint);font-weight:700">🍃 毎日できなくても大丈夫。戻った日が、再開の日です。</p>
        </div>

        <div class="onboarding-actions">
          <button class="primary-button full" data-action="finish-onboarding">はじめる</button>
          <button class="quiet-button full" data-action="open-demo">先にデモを見る</button>
          <p class="tiny muted" style="text-align:center">ログイン不要・記録はこの端末の中に保存されます</p>
        </div>
      </main>`;
  }

  function renderRhythmCard() {
    const intervals = REVIEW_INTERVALS.map((day, index) => `
      ${index ? '<span class="rhythm-arrow">›</span>' : ""}
      <span class="rhythm-dot">${day}日</span>`).join("");
    return `
      <section class="card">
        <div class="row top">
          <span class="icon-box orange">🧠</span>
          <div>
            <h2 style="font-size:1rem;line-height:1.4">忘却曲線を参考にした復習リズム</h2>
            <p class="caption muted">思い出す頃を、自分で決めなくて大丈夫</p>
          </div>
        </div>
        <div class="rhythm-row" aria-label="1日後、3日後、7日後、14日後、30日後、90日後">${intervals}</div>
        <p class="caption muted">まずは翌日。その後は3・7・14・30・90日を目安に表示します。「覚えてる・ちょっと怪しい・忘れた」に合わせて次回を調整します。</p>
      </section>`;
  }

  function renderShell() {
    const content = {
      today: renderToday,
      records: renderRecords,
      timer: renderTimer,
      profile: renderProfile
    }[currentView]();
    const showInstall = deferredInstallPrompt && !installBannerDismissed && !isStandalone();

    return `
      <div class="app-frame">
        <main class="screen stack ${showInstall ? "with-install" : ""}">${content}</main>
      </div>
      ${showInstall ? renderInstallBanner() : ""}
      ${renderBottomNav()}
      ${renderModal()}`;
  }

  function renderBottomNav() {
    const entries = [
      ["today", "☀", "今日"],
      ["records", "▥", "記録"],
      ["add", "+", "追加"],
      ["timer", "◷", "タイマー"],
      ["profile", "●", "マイページ"]
    ];
    return `<nav class="bottom-nav" aria-label="メインメニュー">
      ${entries.map(([view, icon, label]) => `
        <button class="nav-button ${view === "add" ? "add" : ""} ${currentView === view ? "active" : ""}"
          ${view === "add" ? 'data-action="open-add"' : `data-view="${view}"`} aria-label="${label}">
          <span class="nav-icon" aria-hidden="true">${icon}</span>
          <span class="nav-label">${label}</span>
        </button>`).join("")}
    </nav>`;
  }

  function renderInstallBanner() {
    return `<aside class="install-banner">
      <img class="brand-icon" src="icons/icon-192.png" alt="">
      <div class="grow">
        <strong style="font-size:.84rem">Androidにインストール</strong>
        <p class="tiny muted">ホーム画面からすぐ開けます</p>
      </div>
      <button class="primary-button" data-action="install-app">追加</button>
      <button class="quiet-button" data-action="dismiss-install" aria-label="閉じる">×</button>
    </aside>`;
  }

  function renderToday() {
    const dueItems = state.items.filter(isDue).sort((a, b) => new Date(a.nextReviewAt) - new Date(b.nextReviewAt));
    const recent = [...state.items].filter(item => !item.isArchived).sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt)).slice(0, 3);
    return `
      <header class="top-header">
        <div>
          <h1 class="title-lg">${greeting()}</h1>
          <p class="date">${formatFullDate()}</p>
        </div>
        <button class="circle-button" data-action="open-add" aria-label="勉強を記録">＋</button>
      </header>

      ${renderReviewHero(dueItems)}
      ${renderTodayPlanSection()}
      ${state.items.length ? renderTodayProgress() : renderGettingStarted()}
      ${recent.length ? renderRecentItems(recent) : ""}`;
  }

  function renderReviewHero(dueItems) {
    const empty = dueItems.length === 0;
    const noItems = state.items.length === 0;
    const title = empty ? (noItems ? "まずは1つ、入れてみよう" : "今日はここまでで大丈夫") : `あと ${dueItems.length}件 だけ`;
    const detail = empty
      ? (noItems ? "きれいに書かなくても大丈夫。覚えておきたいことを、そのまま残せます。" : (reviewsToday() ? "今日の復習、おつかれさまでした 🎉" : "復習はありません。自分のペースで続けましょう。"))
      : `${escapeHTML(itemTitle(dueItems[0]))}${dueItems.length > 1 ? " ほか" : ""}`;
    return `<section class="gradient-card">
      <div class="row top space-between">
        <div class="grow">
          <p style="font-weight:700;color:rgba(255,255,255,.82)">今日の復習</p>
          <div class="hero-count">${title}</div>
        </div>
        <span class="hero-icon">${empty ? "✓" : "▤"}</span>
      </div>
      <p class="caption">${detail}</p>
      <button class="primary-button white full" style="margin-top:18px" data-action="${empty ? "open-add" : "start-review"}">
        ${empty ? (noItems ? "＋ 最初の記録を追加" : "＋ 勉強を記録") : "▶ 復習を始める"}
      </button>
    </section>`;
  }

  function activePlans() {
    return state.plans.filter(plan => !plan.isArchived).sort((a, b) => new Date(a.examDate) - new Date(b.examDate));
  }

  function currentTasks(plan) {
    const today = dayStart();
    const week = startOfWeek(today);
    return (plan.tasks || [])
      .filter(task => !task.completedAt)
      .filter(task => {
        const scheduled = dateFromKey(task.scheduledDate) || new Date(task.scheduledDate);
        return plan.scheduleUnit === "week" ? startOfWeek(scheduled) <= week : dayStart(scheduled) <= today;
      })
      .sort((a, b) => new Date(a.scheduledDate) - new Date(b.scheduledDate));
  }

  function renderTodayPlanSection() {
    const plans = activePlans();
    if (!plans.length) {
      return `<section class="stack-sm">
        <div class="section-title"><h2>今日の予定</h2><button class="quiet-button" data-action="open-plans">計画を見る</button></div>
        <button class="card list-row" data-action="open-plan-choice">
          <span class="icon-box">▦</span>
          <span class="grow"><strong class="list-title">試験までの計画を作る</strong><span class="list-subtitle">日付ごとでも週ごとでも、無理なく提案</span></span>
          <span class="chevron">›</span>
        </button>
      </section>`;
    }

    const plan = plans[0];
    const tasks = currentTasks(plan).slice(0, 3);
    return `<section class="stack-sm">
      <div class="section-title"><h2>今日の予定</h2><button class="quiet-button" data-action="open-plans">計画を見る</button></div>
      <div class="card list-card">
        <button class="list-row" data-action="open-plan" data-plan-id="${plan.id}">
          <span class="icon-box">▦</span>
          <span class="grow"><strong class="list-title">${escapeHTML(plan.title)}</strong><span class="list-subtitle">${plan.scheduleUnit === "week" ? "今週・できる分だけ" : "今日・できる分だけ"}</span></span>
          <span class="chevron">›</span>
        </button>
        ${tasks.length ? tasks.map(task => renderCompactTask(plan, task)).join("") : `<div class="list-row"><span class="icon-box mint">✓</span><span class="grow"><strong class="list-title">今の予定は完了です</strong><span class="list-subtitle">できた分が、ちゃんと積み上がっています。</span></span></div>`}
      </div>
    </section>`;
  }

  function renderCompactTask(plan, task) {
    const progress = taskProgress(task);
    const progressText = task.progressUnit ? `${progress}${task.targetAmount ? `/${task.targetAmount}` : ""}${unitTitle(task.progressUnit)}` : `目安${task.plannedMinutes || plan.dailyMinutes}分`;
    return `<div class="list-row list-divider">
      <button class="task-check ${task.completedAt ? "done" : ""}" data-action="toggle-task" data-plan-id="${plan.id}" data-task-id="${task.id}" aria-label="完了にする">${task.completedAt ? "✓" : ""}</button>
      <button class="task-content-button grow" data-action="open-task" data-plan-id="${plan.id}" data-task-id="${task.id}">
        <strong class="list-title">${escapeHTML(task.title)}</strong>
        <span class="list-subtitle">${escapeHTML(progressText)}</span>
      </button>
    </div>`;
  }

  function renderGettingStarted() {
    return `<section class="stack-sm">
      <div class="section-title"><h2>こんな記録で大丈夫</h2></div>
      <div class="card list-card">
        ${exampleRow("あ", "acquire", "獲得する")}
        ${exampleRow("▤", "使っている参考書", "P.12〜20・30分")}
        ${exampleRow("▧", "ノートの写真", "写真だけでもOK")}
      </div>
      <p class="tiny muted">明日になったら、最初の復習をお知らせします。</p>
    </section>`;
  }

  function exampleRow(icon, title, detail) {
    return `<div class="list-row"><span class="icon-box">${icon}</span><span class="grow"><strong class="list-title">${title}</strong><span class="list-subtitle">${detail}</span></span></div>`;
  }

  function renderTodayProgress() {
    const weekStart = startOfWeek();
    const weekEnd = new Date(weekStart);
    weekEnd.setDate(weekEnd.getDate() + 7);
    const days = distinctStudyDays(weekStart, weekEnd);
    let message = "1分だけでも、立派な積み上げです。";
    if (todaySeconds() > 0) message = `今日は${formatDuration(todaySeconds())}も勉強できました。`;
    else if (reviewsToday() > 0) message = `今日は${reviewsToday()}件、思い出す時間を作れました。`;
    else if (days > 0) message = `今週は${days}日、勉強に向き合えています。`;
    return `<section class="stack-sm">
      <div class="section-title"><h2>今日の積み上げ</h2></div>
      <div class="metric-grid">
        ${metricCard("◷", "今日の勉強", formatDuration(todaySeconds()), "mint")}
        ${metricCard("↻", "今日の復習", `${reviewsToday()}件`, "orange")}
      </div>
      <div class="card compact row"><span style="color:var(--accent)">✦</span><strong style="font-size:.84rem">${message}</strong></div>
    </section>`;
  }

  function metricCard(icon, title, value, tint = "") {
    return `<div class="card metric-card"><span class="icon-box ${tint}">${icon}</span><div class="metric-value">${escapeHTML(value)}</div><p class="tiny muted">${escapeHTML(title)}</p></div>`;
  }

  function renderRecentItems(items) {
    return `<section class="stack-sm">
      <div class="section-title"><h2>最近の記録</h2><span class="muted">今週 ${formatDuration(weekSeconds())}</span></div>
      <div class="card list-card">${items.map(renderItemRow).join("")}</div>
    </section>`;
  }

  function renderItemRow(item) {
    const [icon] = sourceInfo(item.sourceType);
    return `<button class="list-row" data-action="open-item" data-item-id="${item.id}">
      <span class="icon-box">${icon}</span>
      <span class="grow">
        <strong class="list-title">${escapeHTML(itemTitle(item))}</strong>
        <span class="list-subtitle">${escapeHTML(itemPreview(item))}</span>
        ${studyTag(item.tagName, item.tagColor)}
        ${item.nextReviewAt ? `<span class="review-date">↻ ${escapeHTML(reviewDateText(item))}</span>` : ""}
      </span>
      <span class="chevron">›</span>
    </button>`;
  }

  function renderRecords() {
    let items = [...state.items].sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt));
    if (recordsFilter === "due") items = items.filter(isDue);
    if (recordsFilter === "complete") items = items.filter(item => item.isArchived || !item.nextReviewAt);
    if (recordsSearch) {
      const query = recordsSearch.toLocaleLowerCase("ja");
      items = items.filter(item => [itemTitle(item), itemPreview(item), item.tagName, item.bookTitle]
        .filter(Boolean).join(" ").toLocaleLowerCase("ja").includes(query));
    }

    return `
      <header class="top-header"><h1 class="title-lg">記録</h1></header>
      <form class="search-form" id="search-form">
        <input name="query" value="${escapeHTML(recordsSearch)}" placeholder="タイトルやメモを検索" aria-label="記録を検索">
        <button type="submit" aria-label="検索">⌕</button>
      </form>
      <div class="filter-row" role="tablist">
        ${[["all", "すべて"], ["due", "復習待ち"], ["complete", "完了"]].map(([value, label]) => `<button class="chip ${recordsFilter === value ? "active" : ""}" data-action="filter-records" data-filter="${value}">${label}</button>`).join("")}
      </div>
      ${items.length ? `<div class="card list-card">${items.map(renderItemRow).join("")}</div>` : `<div class="card empty-state"><span class="empty-icon">▥</span><strong>${state.items.length ? "見つかりませんでした" : "記録はまだありません"}</strong><p class="caption muted">${state.items.length ? "検索条件を変えてみてください。" : "雑なメモや写真だけでも大丈夫です。"}</p><button class="secondary-button" data-action="open-add">最初の記録を追加</button></div>`}`;
  }

  function timerElapsed() {
    if (!state.activeTimer?.startedAt) return 0;
    return Math.max(0, Math.floor((Date.now() - new Date(state.activeTimer.startedAt).getTime()) / 1000));
  }

  function renderTimer() {
    const running = Boolean(state.activeTimer);
    const recent = [...state.sessions].sort((a, b) => new Date(b.startedAt) - new Date(a.startedAt)).slice(0, 5);
    return `
      <header class="top-header"><h1 class="title-lg">勉強タイマー</h1></header>
      <section class="timer-ring ${running ? "running" : ""}">
        <div>
          <div id="timer-display" class="timer-display">${formatTimer(timerElapsed())}</div>
          <p class="timer-label">${running ? "勉強中です" : "自分のペースで始めよう"}</p>
        </div>
      </section>
      <button class="${running ? "danger-button" : "primary-button"} full" data-action="${running ? "stop-timer" : "start-timer"}">${running ? "■ 勉強を終了" : "▶ 勉強を開始"}</button>
      <p class="caption muted" style="text-align:center">画面を閉じても、開始時刻から経過時間を計算します。</p>
      <section class="stack-sm">
        <div class="section-title"><h2>最近のタイマー</h2></div>
        ${recent.length ? `<div class="card list-card">${recent.map(session => `<div class="list-row"><span class="icon-box mint">◷</span><span class="grow"><strong class="list-title">${formatDuration(session.durationSeconds)}</strong><span class="list-subtitle">${formatMonthDay(session.startedAt)}に勉強</span></span></div>`).join("")}</div>` : `<div class="card empty-state"><span class="empty-icon">◷</span><strong>まだ計測していません</strong><p class="caption muted">1分だけでも、そのまま積み上がります。</p></div>`}
      </section>`;
  }

  function startTimerTicker() {
    const update = () => {
      const display = document.querySelector("#timer-display");
      if (display) display.textContent = formatTimer(timerElapsed());
    };
    update();
    if (state.activeTimer) timerTicker = setInterval(update, 1000);
  }

  function recentChart() {
    const points = [];
    for (let offset = 6; offset >= 0; offset -= 1) {
      const date = dayStart();
      date.setDate(date.getDate() - offset);
      const end = new Date(date);
      end.setDate(end.getDate() + 1);
      points.push({ date, seconds: durationInRange(date, end) });
    }
    const max = Math.max(1, ...points.map(point => point.seconds));
    return `<div class="chart" aria-label="直近7日の勉強時間">
      ${points.map(point => {
        const height = Math.max(4, Math.round((point.seconds / max) * 100));
        const label = new Intl.DateTimeFormat("ja-JP", { weekday: "narrow" }).format(point.date);
        return `<div class="bar-item" title="${formatDuration(point.seconds)}"><div class="bar-track"><div class="bar ${isSameDay(point.date, new Date()) ? "today" : ""}" style="height:${height}%"></div></div><span class="bar-label">${label}</span></div>`;
      }).join("")}
    </div>`;
  }

  function renderProfile() {
    const weekStart = startOfWeek();
    const weekEnd = new Date(weekStart); weekEnd.setDate(weekEnd.getDate() + 7);
    const now = new Date();
    const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
    const monthEnd = new Date(now.getFullYear(), now.getMonth() + 1, 1);
    const streak = currentStreak();
    return `
      <header class="top-header"><h1 class="title-lg">マイページ</h1></header>
      <section class="gradient-card" style="background:linear-gradient(135deg,var(--mint),#4ca9b6)">
        <div class="row"><span class="hero-icon">${todaySeconds() ? "✦" : "👋"}</span><div><strong>${todaySeconds() ? "今日も積み上がっています" : "いつでも、ここから再開できます"}</strong><p class="caption">${todaySeconds() ? `${formatDuration(todaySeconds())}も勉強できました。` : "まずは1分だけでも十分です。"}</p></div></div>
      </section>
      <section class="stack-sm"><div class="section-title"><h2>勉強時間</h2></div><div class="metric-grid">
        ${metricCard("☀", "今日", formatDuration(todaySeconds()), "orange")}
        ${metricCard("▦", "今週", formatDuration(weekSeconds()), "mint")}
        ${metricCard("◫", "今月", formatDuration(monthSeconds()))}
        ${metricCard("◷", "これまで", formatDuration(totalSeconds()))}
      </div></section>
      <section class="card stack-sm"><div class="section-title"><h2>直近7日</h2></div>${recentChart()}</section>
      <section class="stack-sm"><div class="section-title"><h2>続けられています</h2></div><div class="card list-card">
        ${profileInfoRow("▦", `今週は${distinctStudyDays(weekStart, weekEnd)}日、勉強しました`, "mint")}
        ${profileInfoRow("◫", `今月は${distinctStudyDays(monthStart, monthEnd)}日、勉強しました`)}
        ${profileInfoRow("↻", `これまでに${state.reviews.length}回、復習しました`, "orange")}
        ${streak ? profileInfoRow("🔥", `${streak}日続けて積み上げています`, "orange") : ""}
      </div><p class="tiny muted">毎日でなくても大丈夫。戻ってきた日から、また続きます。</p></section>
      <section class="stack-sm"><div class="section-title"><h2>設定・便利な機能</h2></div><div class="card list-card">
        ${settingsButton("▶", "使い方とデモ", "忘却曲線の考え方を見本で確認", "open-guide")}
        ${settingsButton("▦", "学習計画", "手入力・ChatGPTの出力から作成", "open-plans")}
        ${settingsButton("✦", "AI用プロンプト", "復習内容・学習計画を作る", "open-prompts")}
        ${settingsButton("⬇", "バックアップ", "JSONファイルに書き出す", "export-data")}
        <label class="list-row" style="cursor:pointer"><span class="icon-box mint">⬆</span><span class="grow"><strong class="list-title">バックアップを読み込む</strong><span class="list-subtitle">同じPWAや別のAndroidへ移す</span></span><input id="backup-file" type="file" accept="application/json" hidden></label>
        ${settingsButton(isStandalone() ? "✓" : "⌂", isStandalone() ? "インストール済み" : "ホーム画面に追加", isStandalone() ? "アプリとして利用しています" : "AndroidではChromeのメニューから追加できます", deferredInstallPrompt ? "install-app" : "show-install-help")}
      </div></section>
      <section class="card compact row"><span class="icon-box mint">◇</span><div class="grow"><strong style="font-size:.84rem">この端末内に保存</strong><p class="tiny muted">ログインもサーバー送信もありません</p></div></section>
      <button class="danger-button full" data-action="reset-data">この端末のデータをすべて消す</button>`;
  }

  function profileInfoRow(icon, text, tint = "") {
    return `<div class="list-row"><span class="icon-box ${tint}">${icon}</span><span class="grow"><strong class="list-title" style="font-size:.86rem">${escapeHTML(text)}</strong></span></div>`;
  }

  function settingsButton(icon, title, detail, action) {
    return `<button class="list-row" data-action="${action}"><span class="icon-box">${icon}</span><span class="grow"><strong class="list-title">${escapeHTML(title)}</strong><span class="list-subtitle">${escapeHTML(detail)}</span></span><span class="chevron">›</span></button>`;
  }

  function renderModal() {
    if (!activeModal) return "";
    const content = {
      demo: renderDemoModal,
      add: renderAddModal,
      review: renderReviewModal,
      reviewDone: renderReviewDoneModal,
      item: renderItemModal,
      timerDone: renderTimerDoneModal,
      plans: renderPlansModal,
      planChoice: renderPlanChoiceModal,
      manualPlan: renderManualPlanModal,
      aiPlan: renderAIPlanModal,
      plan: renderPlanModal,
      task: renderTaskModal,
      addTask: renderAddTaskModal,
      guide: renderGuideModal,
      prompts: renderPromptsModal,
      installHelp: renderInstallHelpModal
    }[activeModal.type];
    if (!content) return "";
    return `<div class="modal-backdrop" data-action="backdrop-close"><section class="modal-sheet ${activeModal.centered ? "centered" : ""}" role="dialog" aria-modal="true">${content()}</section></div>`;
  }

  function sheetHeader(title, backAction = null) {
    return `<div class="sheet-handle"></div><header class="sheet-header">
      ${backAction ? `<button class="close-button" data-action="${backAction}" aria-label="戻る">‹</button>` : `<span style="width:38px"></span>`}
      <h2>${escapeHTML(title)}</h2>
      <button class="close-button" data-action="close-modal" aria-label="閉じる">×</button>
    </header>`;
  }

  function renderDemoModal() {
    return `${sheetHeader("デモ")}<div class="sheet-body">
      <div class="card compact row demo-notice"><span class="icon-box">▶</span><div><strong>これは見本です</strong><p class="caption muted">実際の記録や予定には追加されません</p></div></div>
      ${renderRhythmCard()}
      <section class="card demo-plan stack-sm">
        <p class="caption">▦ 週間スケジュールの例</p>
        <h3 class="title-md">資格試験の勉強</h3>
        <p class="muted">今週・できる分だけ</p>
        <div class="pace-grid" style="margin-top:12px"><div class="pace-item"><div class="pace-value">週5日</div><div class="pace-label">学習ペース</div></div><div class="pace-item"><div class="pace-value">30分</div><div class="pace-label">1日の目安</div></div><div class="pace-item"><div class="pace-value">1回</div><div class="pace-label">進んだ記録</div></div></div>
      </section>
      <section class="stack-sm"><div class="section-title"><h2>今週の予定</h2><span class="muted">デモ</span></div><div class="card list-card">
        <div class="task-row"><span class="task-check"></span><div><strong class="list-title">参考書1〜44ページを読み、要点を確認する</strong><div class="task-meta"><span style="color:var(--accent);font-weight:700">▤ 10/44ページ</span><span>23%</span></div><div class="progress-track" style="margin-top:8px"><div class="progress-fill" style="--progress:23%"></div></div></div></div>
        <div class="task-row"><span class="task-check"></span><div><strong class="list-title">過去問を解き、答え合わせをする</strong><div class="task-meta"><span>目安60分</span></div></div></div>
        <div class="task-row"><span class="task-check"></span><div><strong class="list-title">間違えた問題を解き直す</strong><div class="task-meta"><span>目安30分</span></div></div></div>
      </div></section>
      <section class="card row top"><span class="icon-box orange">↻</span><div><strong>参考書で覚えたい言葉</strong><p class="caption muted">進んだところで見つけた内容を紐づけ、明日から復習できます。</p></div></section>
      <button class="primary-button full" data-action="${state.onboarded ? "close-modal" : "finish-onboarding"}">${state.onboarded ? "閉じる" : "このまま始める"}</button>
    </div>`;
  }

  function sourceRadio(value, icon, label, selected) {
    return `<label class="source-option"><input type="radio" name="sourceType" value="${value}" ${selected === value ? "checked" : ""}><span><b>${icon}</b>${label}</span></label>`;
  }

  function renderAddModal() {
    const prefill = activeModal.prefill || {};
    const source = prefill.sourceType || "quick";
    const plan = prefill.linkedTaskId ? state.plans.find(candidate => candidate.tasks?.some(task => task.id === prefill.linkedTaskId)) : null;
    const tagName = prefill.tagName || plan?.title || "";
    const materialOptions = state.materials.map(name => `<option value="${escapeHTML(name)}"></option>`).join("");
    return `${sheetHeader("勉強を記録")}<div class="sheet-body"><form id="add-study-form" class="form-grid">
      <input type="hidden" name="linkedTaskId" value="${escapeHTML(prefill.linkedTaskId || "")}">
      <input type="hidden" name="sessionId" value="${escapeHTML(prefill.sessionId || "")}">
      <div class="source-tabs">
        ${sourceRadio("quick", "✦", "かんたん", source)}
        ${sourceRadio("word", "あ", "単語", source)}
        ${sourceRadio("book", "▤", "教材・本", source)}
        ${sourceRadio("web", "↗", "Web", source)}
        ${sourceRadio("photo", "▧", "写真", source)}
        ${sourceRadio("timeOnly", "◷", "時間だけ", source)}
      </div>

      <label class="field source-group" data-sources="quick word book web photo"><span>タイトル <small class="muted">任意</small></span><input name="title" value="${escapeHTML(prefill.title || "")}" placeholder="例：今日覚えたこと"></label>
      <label class="field source-group" data-sources="quick"><span>メモ</span><textarea name="memo" placeholder="あとで思い出せる程度でOK">${escapeHTML(prefill.memo || "")}</textarea></label>
      <div class="source-group field-row" data-sources="word"><label class="field"><span>単語</span><input name="word" placeholder="acquire"></label><label class="field"><span>意味</span><input name="meaning" placeholder="獲得する"></label></div>
      <div class="source-group stack-sm" data-sources="book"><label class="field"><span>教材・参考書</span><input name="bookTitle" list="material-list" placeholder="教材や参考書名"><datalist id="material-list">${materialOptions}</datalist></label><div class="field-row"><label class="field"><span>開始ページ</span><input type="number" min="1" name="pageFrom" inputmode="numeric"></label><label class="field"><span>終了ページ</span><input type="number" min="1" name="pageTo" inputmode="numeric"></label></div><label class="check-row"><input type="checkbox" name="saveMaterial" checked><span>この教材を保存し、次回から選べるようにする</span></label></div>
      <label class="field source-group" data-sources="web"><span>URL</span><input type="url" name="sourceURL" placeholder="https://..."></label>
      <div class="field source-group" data-sources="photo"><span>写真</span><input id="photo-input" type="file" accept="image/*" capture="environment"><small>カメラまたはアルバムから選べます。端末内保存用に圧縮します。</small><img id="photo-preview" class="photo-preview hidden" alt="選択した写真"></div>

      <details class="card compact">
        <summary style="cursor:pointer;font-weight:750;color:var(--accent)">✦ AIで覚えたいことをまとめて追加</summary>
        <div class="stack-sm" style="margin-top:13px">
          <p class="caption muted">プロンプトをChatGPTやGeminiへ送り、勉強した文章や写真を続けて送ります。返ってきた回答を貼ると、重要な言葉や要点を3〜5件まとめて登録できます。</p>
          <button class="secondary-button full" type="button" data-action="copy-memory-prompt">1. AI用プロンプトをコピー</button>
          <label class="field"><span>2. AIの回答を貼り付け</span><textarea id="bulk-memory-text" placeholder="[覚えること]\nタイトル: ...\nメモ: ...\n確認ポイント: ...\n[/覚えること]"></textarea></label>
          <p id="bulk-memory-count" class="tiny muted">回答を貼ると、登録される件数を確認できます。</p>
          <button class="primary-button full" type="button" data-action="import-memories">貼り付けた内容をまとめて登録</button>
          <p class="tiny muted">ここから登録した場合、上の1件入力は保存されません。</p>
        </div>
      </details>

      <details class="card compact source-group" data-sources="quick word book web photo"><summary style="cursor:pointer;font-weight:700">1件の詳しい内容 <span class="muted tiny">必要なときだけ</span></summary><div class="stack-sm" style="margin-top:12px"><label class="field"><span>確認ポイント</span><textarea name="checkpoints" placeholder="自分の言葉で説明できる？"></textarea></label><label class="field"><span>元のテキスト</span><textarea name="aiText" placeholder="ChatGPTやGeminiの回答も、そのまま貼り付けられます"></textarea><small>[復習]形式ならタイトル・メモ・確認ポイントを読み取ります。</small></label></div></details>

      <details class="card compact"><summary style="cursor:pointer;font-weight:700">学習タグ <span class="muted tiny">並行して勉強するとき</span></summary><div class="stack-sm" style="margin-top:12px"><label class="field"><span>タグ名</span><input name="tagName" value="${escapeHTML(tagName)}" list="tag-list" placeholder="例：資格試験、英語、学校"><datalist id="tag-list">${[...new Set(state.items.map(item => item.tagName).filter(Boolean))].map(name => `<option value="${escapeHTML(name)}"></option>`).join("")}</datalist></label><div class="color-options">${Object.keys(TAG_COLORS).map((color, index) => `<label class="color-option" style="--color:${TAG_COLORS[color]}"><input type="radio" name="tagColor" value="${color}" ${index === 0 ? "checked" : ""}><span aria-label="${color}"></span></label>`).join("")}</div></div></details>

      <div class="field-row"><label class="field"><span>勉強した日</span><input type="date" name="studiedAt" value="${localDateKey()}"></label><label class="field"><span>勉強時間</span><select name="durationMinutes"><option value="0">記録しない</option>${[5, 10, 15, 30, 60].map(value => `<option value="${value}" ${Number(prefill.durationMinutes) === value ? "selected" : ""}>${value}分</option>`).join("")}<option value="custom">自由入力</option></select></label></div>
      <label class="field hidden" id="custom-duration"><span>勉強時間（分）</span><input type="number" min="1" max="1440" name="customDuration" inputmode="numeric"></label>
      <button class="primary-button full" type="submit">記録する</button>
    </form></div>`;
  }

  function parseReviewBody(body) {
    const field = label => {
      const result = body.match(new RegExp(`(?:^|\\n)\\s*${label}\\s*[:：]\\s*([^\\n]*(?:\\n(?!\\s*[^\\n:：]+\\s*[:：])[^\\n]*)*)`, "i"));
      return trimmed(result?.[1]);
    };
    return { title: field("タイトル"), memo: field("メモ"), checkpoints: field("確認ポイント") };
  }

  function parseManyReviewBlocks(text) {
    const value = String(text || "");
    const results = [];
    const pattern = /\[(覚えること|復習)\]([\s\S]*?)\[\/\1\]/gi;
    let match;
    while ((match = pattern.exec(value)) && results.length < 20) {
      const parsed = parseReviewBody(match[2]);
      if (parsed.title || parsed.memo || parsed.checkpoints) results.push(parsed);
    }
    return results;
  }

  function parseReviewBlock(text) {
    const many = parseManyReviewBlocks(text);
    if (many.length) return { ...many[0], originalText: trimmed(text) };
    return { ...parseReviewBody(String(text || "")), originalText: trimmed(text) };
  }

  function syncAddSourceGroups() {
    const selected = document.querySelector('input[name="sourceType"]:checked')?.value || "quick";
    document.querySelectorAll(".source-group").forEach(group => {
      const supported = String(group.dataset.sources || "").split(" ");
      group.classList.toggle("hidden", !supported.includes(selected));
    });
  }

  function renderReviewModal() {
    const queue = activeModal.queue || [];
    const item = state.items.find(candidate => candidate.id === queue[activeModal.index || 0]);
    if (!item) return `${sheetHeader("今日の復習")}<div class="sheet-body"><div class="empty-state"><strong>復習は完了しました</strong></div></div>`;
    const revealed = Boolean(activeModal.revealed);
    const answer = [item.meaning, item.memo, item.originalText, item.bookTitle && itemPreview(item)].filter(Boolean).join("\n\n") || "内容を思い出せたら十分です。";
    return `${sheetHeader("今日の復習")}<div class="sheet-body">
      <div class="row space-between caption muted"><span>${(activeModal.index || 0) + 1} / ${queue.length}</span><span>${studyTag(item.tagName, item.tagColor)}</span></div>
      <div class="progress-track"><div class="progress-fill" style="--progress:${(((activeModal.index || 0) + 1) / queue.length) * 100}%"></div></div>
      <section class="card review-card"><div class="review-content"><span class="icon-box orange">↻</span><h2 class="review-title">${escapeHTML(itemTitle(item))}</h2>${item.checkpoints ? `<p class="caption" style="color:var(--accent);font-weight:700">${escapeHTML(item.checkpoints)}</p>` : ""}${revealed ? `<div class="review-answer">${escapeHTML(answer)}</div>${item.photoData ? `<img class="photo-preview" src="${item.photoData}" alt="復習する写真">` : ""}` : `<button class="secondary-button full" data-action="reveal-answer">答えを見る</button>`}</div></section>
      ${revealed ? `<div class="review-buttons">
        ${reviewButton("remembered", "覚えてる", "次の復習へ進みます", "✓")}
        ${reviewButton("unsure", "ちょっと怪しい", "2日後にもう一度", "?")}
        ${reviewButton("forgotten", "忘れた", "明日また会いましょう", "↻")}
      </div>` : ""}
    </div>`;
  }

  function reviewButton(result, title, subtitle, icon) {
    return `<button class="review-result ${result}" data-action="rate-review" data-result="${result}"><span><strong>${title}</strong><small>${subtitle}</small></span><b>${icon}</b></button>`;
  }

  function renderReviewDoneModal() {
    return `${sheetHeader("復習できました")}<div class="sheet-body"><div class="card empty-state"><span class="empty-icon" style="color:var(--mint);background:var(--mint-soft)">✓</span><h2>今日の復習、おつかれさまでした</h2><p class="caption muted">思い出そうとしたこと自体が、ちゃんと積み上がっています。</p></div><button class="primary-button full" data-action="close-modal">今日へ戻る</button></div>`;
  }

  function renderItemModal() {
    const item = state.items.find(candidate => candidate.id === activeModal.itemId);
    if (!item) return `${sheetHeader("記録の詳細")}<div class="sheet-body"><p>記録が見つかりません。</p></div>`;
    const [icon, sourceName] = sourceInfo(item.sourceType);
    return `${sheetHeader("記録の詳細")}<div class="sheet-body">
      <section class="card stack-sm"><div class="row top"><span class="icon-box">${icon}</span><div class="grow"><p class="tiny muted">${sourceName}</p><h2 class="title-md">${escapeHTML(itemTitle(item))}</h2>${studyTag(item.tagName, item.tagColor)}</div></div>
        ${item.meaning ? contentBlock("意味", item.meaning) : ""}
        ${item.memo ? contentBlock("メモ", item.memo) : ""}
        ${item.bookTitle ? contentBlock("教材・参考書", `${item.bookTitle}${item.pageFrom || item.pageTo ? `　${itemPreview(item)}` : ""}`) : ""}
        ${item.checkpoints ? contentBlock("確認ポイント", item.checkpoints) : ""}
        ${item.sourceURL ? `<a href="${escapeHTML(item.sourceURL)}" target="_blank" rel="noopener" class="secondary-button" style="text-decoration:none;text-align:center">Webページを開く</a>` : ""}
        ${item.photoData ? `<img class="photo-preview" src="${item.photoData}" alt="記録した写真">` : ""}
      </section>
      <section class="card compact row"><span class="icon-box orange">↻</span><div class="grow"><strong>${escapeHTML(reviewDateText(item))}</strong><p class="tiny muted">復習ステージ ${Number(item.reviewStage || 0) + 1}</p></div></section>
      <div class="button-row"><button class="secondary-button" data-action="review-item-now" data-item-id="${item.id}">今すぐ復習</button><button class="secondary-button" data-action="toggle-archive" data-item-id="${item.id}">${item.isArchived ? "再開する" : "完了にする"}</button></div>
      <button class="danger-button full" data-action="delete-item" data-item-id="${item.id}">この記録を削除</button>
    </div>`;
  }

  function contentBlock(title, text) {
    return `<div class="list-divider" style="padding-top:13px"><p class="tiny muted">${escapeHTML(title)}</p><p style="margin-top:5px;line-height:1.65;white-space:pre-wrap">${escapeHTML(text)}</p></div>`;
  }

  function renderTimerDoneModal() {
    return `${sheetHeader("勉強できました")}<div class="sheet-body"><div class="card empty-state"><span class="empty-icon" style="color:var(--mint);background:var(--mint-soft)">✓</span><h2>${formatDuration(activeModal.durationSeconds)}も勉強できました</h2><p class="caption muted">時間はすでに記録されています。内容はあとからでも大丈夫です。</p></div><button class="primary-button full" data-action="timer-add-content">内容も残す</button><button class="quiet-button full" data-action="close-modal">時間だけで完了</button></div>`;
  }

  function renderPlansModal() {
    const plans = activePlans();
    return `${sheetHeader("学習計画")}<div class="sheet-body">
      <div class="button-row"><button class="primary-button" data-action="open-plan-choice">＋ 計画を追加</button><button class="secondary-button" data-action="open-ai-plan">AIから貼り付け</button></div>
      ${plans.length ? plans.map(renderPlanCard).join("") : `<div class="card empty-state"><span class="empty-icon">▦</span><strong>計画はまだありません</strong><p class="caption muted">日付ごとでも週ごとでも作れます。細かく決めなくて大丈夫です。</p></div>`}
    </div>`;
  }

  function renderPlanCard(plan) {
    const tasks = plan.tasks || [];
    const completed = tasks.filter(task => task.completedAt).length;
    const progress = planProgress(plan);
    const days = Math.ceil((dayStart(new Date(plan.examDate)) - dayStart()) / 86400000);
    return `<button class="card plan-card full" data-action="open-plan" data-plan-id="${plan.id}" style="border:0;text-align:left">
      <div class="row top"><span class="icon-box">▦</span><div class="grow"><h3>${escapeHTML(plan.title)}</h3><p class="caption muted">${days < 0 ? "試験日を迎えました" : days === 0 ? "今日は試験日です" : `試験まであと${days}日`}</p></div><span class="chevron">›</span></div>
      <div class="progress-track" style="margin-top:14px"><div class="progress-fill" style="--progress:${progress}%"></div></div>
      <div class="row space-between tiny muted" style="margin-top:9px"><span>${completed}/${tasks.length}件</span><span>${plan.scheduleUnit === "week" ? "週ごと" : "日ごと"}・週${plan.daysPerWeek}日・${plan.dailyMinutes}分</span></div>
    </button>`;
  }

  function renderPlanChoiceModal() {
    return `${sheetHeader("計画の作り方")}<div class="sheet-body"><button class="card list-row" data-action="open-manual-plan"><span class="icon-box">＋</span><span class="grow"><strong class="list-title">かんたんに作る</strong><span class="list-subtitle">目標日と、やることを大まかに入力</span></span><span class="chevron">›</span></button><button class="card list-row" data-action="open-ai-plan"><span class="icon-box orange">✦</span><span class="grow"><strong class="list-title">ChatGPTから貼り付ける</strong><span class="list-subtitle">その人向けに作った予定を、そのまま反映</span></span><span class="chevron">›</span></button></div>`;
  }

  function renderManualPlanModal() {
    const defaultExam = new Date(); defaultExam.setMonth(defaultExam.getMonth() + 2);
    return `${sheetHeader("かんたん計画", "open-plan-choice")}<div class="sheet-body"><form id="manual-plan-form" class="form-grid">
      <label class="field"><span>目標・試験名</span><input name="title" required placeholder="例：資格試験の勉強"></label>
      <label class="field"><span>試験日・目標日</span><input type="date" name="examDate" required value="${localDateKey(defaultExam)}"></label>
      <div class="field-row"><label class="field"><span>予定の単位</span><select name="scheduleUnit"><option value="week">週間単位</option><option value="day">日付単位</option></select></label><label class="field"><span>週の学習日数</span><select name="daysPerWeek">${[2, 3, 4, 5, 6, 7].map(day => `<option value="${day}" ${day === 4 ? "selected" : ""}>週${day}日</option>`).join("")}</select></label></div>
      <label class="field"><span>1日の目安</span><select name="dailyMinutes">${[10, 15, 20, 30, 45, 60, 90].map(value => `<option value="${value}" ${value === 30 ? "selected" : ""}>${value}分</option>`).join("")}</select></label>
      <label class="field"><span>やりたいこと <small class="muted">1行に1つ</small></span><textarea name="tasks" placeholder="参考書1〜44ページを読む\n過去問を解いて答え合わせする\n間違えた問題を解き直す"></textarea><small>空でも作れます。あとから予定を追加できます。</small></label>
      <button class="primary-button full" type="submit">計画を作る</button>
    </form></div>`;
  }

  function studyPlanPrompt() {
    return `あなたは「その人に合う、無理なく続けられる学習計画」を、できるだけ少ないやり取りで作るアシスタントです。\n今日の日付は${localDateKey()}です。\n\n最初に必要なのは原則3点だけです。\n1. 資格名・試験名と、試験日または目標時期\n2. 週にだいたい何回、1回だいたい何分か（おまかせ可）\n3. 過去問中心、参考書中心、授業に合わせる、暗記中心、またはおまかせ\n\n質問は最初の1回だけ、最大3項目をまとめて短くしてください。曖昧でも再質問せず、安全な仮定を示して計画を作ってください。参考書の表紙や目次の写真を添付しても構いません。日付単位か週間単位かは、生活に合わせてあなたが選んでください。過去問中心なら、早い段階から過去問→答え合わせ→間違いの理由確認→参考書で補う→解き直す、の流れにしてください。\n\n最後は必ず次の形式で出力してください。Markdownの表は使いません。\n[学習計画]\n種類: 資格試験\nタイトル: 試験名\n試験日: YYYY-MM-DD\n計画単位: 週間\n週の学習日数: 4\n1日の目安: 30\n方針: 学習方針を短く記載\n予定:\nYYYY-MM-DD | 具体的な学習内容 | 30 | すすめる | ページ | 20\nYYYY-MM-DD | 復習または理解確認 | 20 | 見直す | 問 | -\n[/学習計画]\n\n週間単位の予定日は、その週の月曜日にしてください。進み方は「ページ・問・回・個・なし」、全量が不明なら「-」にしてください。`;
  }

  function renderAIPlanModal() {
    return `${sheetHeader("AI計画を貼り付け", "open-plan-choice")}<div class="sheet-body">
      <section class="card compact"><strong>1. プロンプトをコピー</strong><p class="caption muted">ChatGPTやGeminiで、写真も添えて相談できます。</p><button class="secondary-button full" style="margin-top:10px" data-action="copy-plan-prompt">プロンプトをコピー</button></section>
      <form id="ai-plan-form" class="form-grid"><label class="field"><span>2. AIの回答を貼り付け</span><textarea name="planText" required style="min-height:240px" placeholder="[学習計画]\n種類: 資格試験\nタイトル: ...\n..."></textarea></label><button class="primary-button full" type="submit">この予定を反映する</button></form>
    </div>`;
  }

  function parseAIPlan(text) {
    const block = String(text || "").match(/\[学習計画\]([\s\S]*?)\[\/学習計画\]/i);
    if (!block) return null;
    const lines = block[1].split(/\r?\n/).map(line => line.trim().replace(/^[-*・•]\s*/, "")).filter(Boolean);
    const fields = {};
    const tasks = [];
    let readingTasks = false;
    const aliases = {
      "種類": "kind", "タイトル": "title", "試験名": "title", "試験日": "examDate", "目標日": "examDate",
      "計画単位": "scheduleUnit", "予定単位": "scheduleUnit", "週の学習日数": "daysPerWeek",
      "1日の目安": "dailyMinutes", "1日の学習時間": "dailyMinutes", "方針": "strategy"
    };
    lines.forEach(line => {
      if (/^(予定|スケジュール)\s*[:：]$/i.test(line)) { readingTasks = true; return; }
      if (!readingTasks) {
        const match = line.match(/^([^:：]+)\s*[:：]\s*(.*)$/);
        if (match && aliases[match[1].trim()]) fields[aliases[match[1].trim()]] = match[2].trim();
        return;
      }
      const parts = line.replace(/^\||\|$/g, "").split(/[|｜]/).map(part => part.trim());
      if (parts.length < 2 || !dateFromKey(parts[0]) || /^(内容|予定)$/.test(parts[1]) || parts[0].includes("---")) return;
      const inferred = inferProgress(parts[1]);
      const explicitUnit = parseProgressUnit(parts[4]);
      const noProgress = String(parts[4] || "").includes("なし");
      tasks.push({
        id: uid(), scheduledDate: localDateKey(dateFromKey(parts[0])), title: parts[1], plannedMinutes: numberIn(parts[2]) || null,
        phase: /見直|復習|解き直|間違|答え合わせ/.test(`${parts[3] || ""} ${parts[1]}`) ? "review" : "learn",
        progressUnit: noProgress ? null : (explicitUnit || inferred.unit),
        targetAmount: noProgress ? null : (numberIn(parts[5]) || inferred.target), progress: 0, completedAt: null
      });
    });
    if (!trimmed(fields.title) || !dateFromKey(fields.examDate) || !tasks.length) return null;
    const scheduleUnit = /週|week/i.test(fields.scheduleUnit || "") ? "week" : "day";
    if (scheduleUnit === "week") tasks.forEach(task => { task.scheduledDate = localDateKey(startOfWeek(dateFromKey(task.scheduledDate))); });
    return {
      id: uid(), title: fields.title, kind: /学校|定期|学生/.test(fields.kind || "") ? "school" : (/資格/.test(fields.kind || "") ? "qualification" : "other"),
      examDate: localDateKey(dateFromKey(fields.examDate)), scheduleUnit,
      daysPerWeek: Math.min(7, Math.max(1, numberIn(fields.daysPerWeek) || 4)),
      dailyMinutes: Math.min(600, Math.max(1, numberIn(fields.dailyMinutes) || 30)),
      strategy: trimmed(fields.strategy), createdAt: new Date().toISOString(), isArchived: false, tasks
    };
  }

  function numberIn(value) {
    const match = String(value ?? "").match(/\d+/);
    return match ? Number(match[0]) : null;
  }

  function parseProgressUnit(value) {
    const text = String(value || "").toLowerCase();
    if (text.includes("ページ") || text === "p" || text.includes("page")) return "page";
    if (text.includes("問") || text.includes("question")) return "question";
    if (text.includes("回") || text.includes("年分") || text.includes("round")) return "round";
    if (text.includes("個") || text.includes("項目") || text.includes("item")) return "item";
    return null;
  }

  function inferProgress(title) {
    const range = String(title).match(/(\d+)\s*[〜~\-–—]\s*(\d+)\s*ページ/);
    if (range) return { unit: "page", target: Math.max(1, Number(range[2]) - Number(range[1]) + 1) };
    const page = String(title).match(/(\d+)\s*ページ/);
    if (page) return { unit: "page", target: Number(page[1]) };
    const question = String(title).match(/(\d+)\s*問/);
    if (question) return { unit: "question", target: Number(question[1]) };
    if (/過去問|問題/.test(title)) return { unit: "question", target: null };
    return { unit: null, target: null };
  }

  function renderPlanModal() {
    const plan = state.plans.find(candidate => candidate.id === activeModal.planId);
    if (!plan) return `${sheetHeader("計画の詳細", "open-plans")}<div class="sheet-body"><p>計画が見つかりません。</p></div>`;
    const tasks = [...(plan.tasks || [])].sort((a, b) => new Date(a.scheduledDate) - new Date(b.scheduledDate));
    const days = Math.ceil((dayStart(new Date(plan.examDate)) - dayStart()) / 86400000);
    const grouped = Object.groupBy ? Object.groupBy(tasks, task => task.scheduledDate) : tasks.reduce((result, task) => ((result[task.scheduledDate] ||= []).push(task), result), {});
    return `${sheetHeader("計画の詳細", "open-plans")}<div class="sheet-body">
      <section class="gradient-card stack-sm"><p class="caption">${plan.kind === "school" ? "学校の試験" : plan.kind === "qualification" ? "資格試験" : "学習目標"}・${plan.scheduleUnit === "week" ? "週間単位" : "日付単位"}</p><h2 class="title-md">${escapeHTML(plan.title)}</h2><div class="row space-between"><div><strong>${days < 0 ? "試験日を迎えました" : days === 0 ? "今日は試験日です" : `試験まであと${days}日`}</strong><p class="tiny" style="color:rgba(255,255,255,.76)">目標日 ${formatMonthDay(plan.examDate)}</p></div><span class="welcome-pill" style="color:#fff;background:rgba(255,255,255,.16)">${tasks.filter(task => task.completedAt).length}/${tasks.length} 完了</span></div><div class="progress-track" style="background:rgba(255,255,255,.24)"><div class="progress-fill" style="--progress:${planProgress(plan)}%;background:#fff"></div></div></section>
      <section class="card pace-grid"><div class="pace-item"><div class="pace-value">週${plan.daysPerWeek}日</div><div class="pace-label">学習ペース</div></div><div class="pace-item"><div class="pace-value">${plan.dailyMinutes}分</div><div class="pace-label">1日の目安</div></div><div class="pace-item"><div class="pace-value">${tasks.reduce((sum, task) => sum + Number(task.progress || 0), 0)}</div><div class="pace-label">進んだ量</div></div></section>
      <div class="section-title"><h2>これからの予定</h2><button class="quiet-button" data-action="open-add-task" data-plan-id="${plan.id}">追加</button></div>
      ${Object.keys(grouped).sort().map(date => `<section class="stack-sm"><p class="caption" style="font-weight:750;color:var(--accent)">${plan.scheduleUnit === "week" ? `${formatMonthDay(dateFromKey(date))}〜${formatMonthDay(endOfWeek(dateFromKey(date)))}の週` : formatFullDate(dateFromKey(date))}</p><div class="card">${grouped[date].map(task => renderPlanTaskRow(plan, task)).join("")}</div></section>`).join("") || `<div class="card empty-state"><strong>予定はまだありません</strong></div>`}
      <button class="danger-button full" data-action="delete-plan" data-plan-id="${plan.id}">この計画を削除</button>
    </div>`;
  }

  function renderPlanTaskRow(plan, task) {
    const progress = taskProgress(task);
    const percent = task.targetAmount ? Math.min(100, Math.round(progress / task.targetAmount * 100)) : 0;
    return `<div class="task-row"><button class="task-check ${task.completedAt ? "done" : ""}" data-action="toggle-task" data-plan-id="${plan.id}" data-task-id="${task.id}">${task.completedAt ? "✓" : ""}</button><button class="task-content-button" data-action="open-task" data-plan-id="${plan.id}" data-task-id="${task.id}"><strong class="list-title" style="${task.completedAt ? "text-decoration:line-through;opacity:.62" : ""}">${escapeHTML(task.title)}</strong><div class="task-meta"><span>${task.phase === "review" ? "↻ 見直す" : "✎ すすめる"}</span><span>目安${task.plannedMinutes || plan.dailyMinutes}分</span>${task.progressUnit ? `<span style="color:var(--accent);font-weight:700">${progress}${task.targetAmount ? `/${task.targetAmount}` : ""}${unitTitle(task.progressUnit)}</span>` : ""}</div>${task.targetAmount ? `<div class="progress-track" style="margin-top:8px"><div class="progress-fill" style="--progress:${percent}%"></div></div>` : ""}</button></div>`;
  }

  function planProgress(plan) {
    const tasks = plan.tasks || [];
    if (!tasks.length) return 0;
    const total = tasks.reduce((sum, task) => {
      if (task.completedAt) return sum + 1;
      if (task.targetAmount) return sum + Math.min(1, taskProgress(task) / task.targetAmount);
      return sum;
    }, 0);
    return Math.round(total / tasks.length * 100);
  }

  function taskProgress(task) {
    return Math.max(0, Number(task.progress || 0));
  }

  function unitTitle(unit) {
    return { page: "ページ", question: "問", item: "個", round: "回" }[unit] || "";
  }

  function renderTaskModal() {
    const plan = state.plans.find(candidate => candidate.id === activeModal.planId);
    const task = plan?.tasks?.find(candidate => candidate.id === activeModal.taskId);
    if (!plan || !task) return `${sheetHeader("予定の進み具合", "back-to-plan")}<div class="sheet-body"><p>予定が見つかりません。</p></div>`;
    const progress = taskProgress(task);
    const percent = task.targetAmount ? Math.min(100, Math.round(progress / task.targetAmount * 100)) : 0;
    const linked = state.items.filter(item => item.linkedTaskId === task.id);
    const quick = task.progressUnit === "round" ? [1, 2, 3] : [1, 5, 10];
    return `${sheetHeader("予定の進み具合", "back-to-plan")}<div class="sheet-body">
      <section class="card stack-sm"><p class="tiny" style="color:var(--accent);font-weight:750">${escapeHTML(plan.title)}</p><h2 class="title-md">${escapeHTML(task.title)}</h2><div class="task-meta"><span>目安${task.plannedMinutes || plan.dailyMinutes}分</span><span>${task.phase === "review" ? "見直す" : "すすめる"}</span></div></section>
      ${task.progressUnit ? `<section class="card stack-sm"><div class="row space-between"><strong>進んだところ</strong><strong style="color:var(--accent)">${progress}${task.targetAmount ? ` / ${task.targetAmount}` : ""}${unitTitle(task.progressUnit)}</strong></div>${task.targetAmount ? `<div class="progress-track"><div class="progress-fill" style="--progress:${percent}%"></div></div>` : ""}<div class="chip-row">${quick.map(amount => `<button class="chip" data-action="add-progress" data-amount="${amount}">＋${amount}${unitTitle(task.progressUnit)}</button>`).join("")}</div><p class="tiny muted">少しだけでも記録すると、途中の達成感が見えます。</p></section>` : ""}
      <button class="primary-button full" data-action="add-linked-memory" data-plan-id="${plan.id}" data-task-id="${task.id}">＋ ここで覚えたいことを追加</button>
      <section class="stack-sm"><div class="section-title"><h2>紐づけた復習</h2><span class="muted">${linked.length}件</span></div>${linked.length ? `<div class="card list-card">${linked.map(renderItemRow).join("")}</div>` : `<div class="card compact caption muted">進めながら見つけた言葉や間違いを、ここから追加できます。</div>`}</section>
      <button class="secondary-button full" data-action="toggle-task" data-plan-id="${plan.id}" data-task-id="${task.id}">${task.completedAt ? "未完了に戻す" : "✓ この予定を完了"}</button>
    </div>`;
  }

  function renderAddTaskModal() {
    return `${sheetHeader("やることを追加", "back-to-plan")}<div class="sheet-body"><form id="add-task-form" class="form-grid"><input type="hidden" name="planId" value="${activeModal.planId}"><label class="field"><span>内容</span><input required name="title" placeholder="例：過去問を10問解く"></label><div class="field-row"><label class="field"><span>予定日</span><input type="date" name="scheduledDate" value="${localDateKey()}"></label><label class="field"><span>目安時間</span><input type="number" min="1" max="600" name="plannedMinutes" value="30"></label></div><label class="field"><span>進み方</span><select name="progressUnit"><option value="">量では測らない</option><option value="page">ページ</option><option value="question">問</option><option value="round">回</option><option value="item">個</option></select></label><label class="field"><span>全部の量 <small class="muted">分かる場合だけ</small></span><input type="number" min="1" name="targetAmount"></label><button class="primary-button full" type="submit">追加する</button></form></div>`;
  }

  function renderGuideModal() {
    return `${sheetHeader("使い方とデモ")}<div class="sheet-body">${renderRhythmCard()}<section class="card stack-sm"><h2 style="font-size:1rem">基本の使い方</h2>${profileInfoRow("1", "勉強した内容を、雑なまま残す")}${profileInfoRow("2", "今日に出てきた内容を思い出す")}${profileInfoRow("3", "3択で答えると次回日を自動調整")}</section><button class="secondary-button full" data-action="open-demo">デモを見る</button></div>`;
  }

  function memoryPrompt(context = "今回勉強した内容") {
    return `あなたは、勉強した内容から「あとで思い出せると役立つこと」だけを選ぶアシスタントです。\n\n今回の勉強：${context}\n\nこのあと私が、勉強した内容・間違えた問題・文章・写真のいずれかを送ります。重要なものだけを3〜5件に絞ってください。細かく分けすぎないでください。\n用語ならタイトルに用語、メモに意味を入れます。考え方や間違いなら、タイトルに短い名前、メモに思い出すための要点を入れます。確認ポイントは、答えを思い出すための短い質問を1つだけにしてください。\n\nそれぞれを必ず次の形式で出力してください。前後の説明やMarkdownの表は不要です。\n\n[覚えること]\nタイトル:\nメモ:\n確認ポイント:\n[/覚えること]\n\n[覚えること]\nタイトル:\nメモ:\n確認ポイント:\n[/覚えること]\n\n内容が少ない場合は、無理に3件作らず1〜2件でも構いません。`;
  }

  function reviewPrompt() {
    return memoryPrompt("今回勉強した内容");
  }

  function renderPromptsModal() {
    return `${sheetHeader("AI用プロンプト")}<div class="sheet-body"><section class="card stack-sm"><h3>覚えたいことを作る</h3><p class="caption muted">重要なものだけ3〜5個に絞ります。</p><div class="code-block">${escapeHTML(reviewPrompt())}</div><button class="secondary-button full" data-copy="review">コピー</button></section><section class="card stack-sm"><h3>学習計画を作る</h3><p class="caption muted">質問は最大3つ・1回だけ。写真にも対応します。</p><div class="code-block">${escapeHTML(studyPlanPrompt())}</div><button class="secondary-button full" data-action="copy-plan-prompt">コピー</button></section></div>`;
  }

  function renderInstallHelpModal() {
    return `${sheetHeader("ホーム画面に追加")}<div class="sheet-body"><section class="card stack-sm"><span class="icon-box">⌂</span><h2>AndroidではChromeから追加</h2><p class="caption muted">Chrome右上の「︙」を開き、「アプリをインストール」または「ホーム画面に追加」を選びます。</p></section><section class="card compact caption muted">インストール項目が出ない場合は、このページがHTTPSで公開されているか確認してください。ローカルファイルを直接開いただけではPWAとして追加できません。</section><button class="primary-button full" data-action="close-modal">分かりました</button></div>`;
  }

  function finishOnboarding() {
    state.onboarded = true;
    activeModal = null;
    saveState();
    render();
  }

  function startReview(itemIds = null) {
    const queue = itemIds || state.items.filter(isDue).sort((a, b) => new Date(a.nextReviewAt) - new Date(b.nextReviewAt)).map(item => item.id);
    if (!queue.length) { showToast("今日の復習はありません"); return; }
    activeModal = { type: "review", queue, index: 0, revealed: false };
    render();
  }

  function rateReview(result) {
    const itemId = activeModal.queue[activeModal.index || 0];
    const item = state.items.find(candidate => candidate.id === itemId);
    if (!item) return;
    const previousStage = Math.max(0, Number(item.reviewStage || 0));
    let newStage;
    let nextReviewAt;
    if (result === "remembered") {
      newStage = Math.min(previousStage + 1, REVIEW_INTERVALS.length);
      nextReviewAt = newStage < REVIEW_INTERVALS.length ? addDays(new Date(), REVIEW_INTERVALS[newStage]) : null;
    } else if (result === "unsure") {
      newStage = Math.max(0, previousStage - 1);
      nextReviewAt = addDays(new Date(), 2);
    } else {
      newStage = 0;
      nextReviewAt = addDays(new Date(), 1);
    }
    item.reviewStage = newStage;
    item.nextReviewAt = nextReviewAt;
    state.reviews.push({ id: uid(), studyItemId: item.id, reviewedAt: new Date().toISOString(), result, previousStage, newStage, nextReviewAt });
    saveState();
    const nextIndex = (activeModal.index || 0) + 1;
    activeModal = nextIndex >= activeModal.queue.length ? { type: "reviewDone" } : { ...activeModal, index: nextIndex, revealed: false };
    render();
  }

  function startTimer() {
    if (state.activeTimer) return;
    state.activeTimer = { startedAt: new Date().toISOString() };
    saveState();
    render();
  }

  function stopTimer() {
    if (!state.activeTimer) return;
    const startedAt = state.activeTimer.startedAt;
    const durationSeconds = Math.max(1, Math.floor((Date.now() - new Date(startedAt).getTime()) / 1000));
    const session = { id: uid(), startedAt, endedAt: new Date().toISOString(), durationSeconds, studyItemId: null };
    state.sessions.push(session);
    state.activeTimer = null;
    saveState();
    activeModal = { type: "timerDone", durationSeconds, sessionId: session.id };
    render();
  }

  async function compressImage(file) {
    if (!file) return null;
    const dataURL = await new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => resolve(reader.result);
      reader.onerror = reject;
      reader.readAsDataURL(file);
    });
    const image = await new Promise((resolve, reject) => {
      const element = new Image();
      element.onload = () => resolve(element);
      element.onerror = reject;
      element.src = dataURL;
    });
    const maxDimension = 1280;
    const scale = Math.min(1, maxDimension / Math.max(image.width, image.height));
    const canvas = document.createElement("canvas");
    canvas.width = Math.max(1, Math.round(image.width * scale));
    canvas.height = Math.max(1, Math.round(image.height * scale));
    canvas.getContext("2d").drawImage(image, 0, 0, canvas.width, canvas.height);
    return canvas.toDataURL("image/jpeg", 0.76);
  }

  function makeStudyItem(form) {
    const rawDuration = form.get("durationMinutes");
    const durationMinutes = rawDuration === "custom" ? Number(form.get("customDuration") || 0) : Number(rawDuration || 0);
    const aiText = trimmed(form.get("aiText"));
    const parsedAI = aiText ? parseReviewBlock(aiText) : {};
    const sourceType = form.get("sourceType") || "quick";
    const word = trimmed(form.get("word"));
    const bookTitle = trimmed(form.get("bookTitle"));
    const title = trimmed(form.get("title")) || parsedAI.title || word || bookTitle || (sourceType === "timeOnly" ? "勉強時間" : (pendingPhotoData ? "勉強した写真" : "勉強の記録"));
    const studiedAtKey = form.get("studiedAt") || localDateKey();
    return {
      item: {
        id: uid(), title, memo: trimmed(form.get("memo")) || parsedAI.memo, word, meaning: trimmed(form.get("meaning")), sourceType,
        originalText: aiText && !parsedAI.title && !parsedAI.memo ? aiText : null, sourceURL: trimmed(form.get("sourceURL")), photoData: pendingPhotoData,
        bookTitle, pageFrom: numberIn(form.get("pageFrom")), pageTo: numberIn(form.get("pageTo")), checkpoints: trimmed(form.get("checkpoints")) || parsedAI.checkpoints,
        tagName: trimmed(form.get("tagName")), tagColor: form.get("tagColor") || "indigo", linkedTaskId: trimmed(form.get("linkedTaskId")),
        studiedAt: dateFromKey(studiedAtKey).toISOString(), createdAt: new Date().toISOString(), nextReviewAt: addDays(studiedAtKey, 1), reviewStage: 0, isArchived: false
      },
      durationMinutes,
      sessionId: trimmed(form.get("sessionId")),
      saveMaterial: form.get("saveMaterial") === "on"
    };
  }

  function submitStudyForm(formElement) {
    const form = new FormData(formElement);
    const payload = makeStudyItem(form);
    state.items.push(payload.item);
    if (payload.saveMaterial && payload.item.bookTitle && !state.materials.includes(payload.item.bookTitle)) state.materials.push(payload.item.bookTitle);
    if (payload.sessionId) {
      const session = state.sessions.find(candidate => candidate.id === payload.sessionId);
      if (session) session.studyItemId = payload.item.id;
    } else if (payload.durationMinutes > 0) {
      const endedAt = new Date(payload.item.studiedAt);
      endedAt.setHours(new Date().getHours(), new Date().getMinutes(), 0, 0);
      const startedAt = new Date(endedAt.getTime() - payload.durationMinutes * 60000);
      state.sessions.push({ id: uid(), startedAt: startedAt.toISOString(), endedAt: endedAt.toISOString(), durationSeconds: payload.durationMinutes * 60, studyItemId: payload.item.id });
    }
    pendingPhotoData = null;
    saveState();
    activeModal = null;
    currentView = "today";
    render();
    showToast("記録しました。明日から復習に出てきます");
  }

  function currentMemoryContext() {
    const formElement = document.querySelector("#add-study-form");
    if (!formElement) return "今回勉強した内容";
    const form = new FormData(formElement);
    const book = trimmed(form.get("bookTitle"));
    const pageFrom = numberIn(form.get("pageFrom"));
    const pageTo = numberIn(form.get("pageTo"));
    const pageText = pageFrom || pageTo ? ` ${pageFrom ? `P.${pageFrom}` : ""}${pageFrom && pageTo ? "〜" : ""}${pageTo ? (pageFrom ? pageTo : `〜P.${pageTo}`) : ""}` : "";
    return trimmed(form.get("title")) || trimmed(form.get("word")) || (book ? `${book}${pageText}` : null) || trimmed(form.get("sourceURL")) || "今回勉強した内容";
  }

  function importMemoriesFromAdd() {
    const formElement = document.querySelector("#add-study-form");
    const pastedText = document.querySelector("#bulk-memory-text")?.value || "";
    const parsedItems = parseManyReviewBlocks(pastedText);
    if (!parsedItems.length) {
      showToast("[覚えること]から始まる回答を読み取れませんでした", 3800);
      return;
    }
    if (!formElement) return;
    const form = new FormData(formElement);
    const studiedAtKey = form.get("studiedAt") || localDateKey();
    const tagName = trimmed(form.get("tagName"));
    const tagColor = form.get("tagColor") || "indigo";
    const linkedTaskId = trimmed(form.get("linkedTaskId"));
    const created = parsedItems.map(parsed => ({
      id: uid(),
      title: String(parsed.title || parsed.memo || "覚えたいこと").slice(0, 80),
      memo: parsed.memo,
      word: null,
      meaning: null,
      sourceType: "quick",
      originalText: null,
      sourceURL: null,
      photoData: null,
      bookTitle: null,
      pageFrom: null,
      pageTo: null,
      checkpoints: parsed.checkpoints,
      tagName,
      tagColor,
      linkedTaskId,
      studiedAt: dateFromKey(studiedAtKey).toISOString(),
      createdAt: new Date().toISOString(),
      nextReviewAt: addDays(studiedAtKey, 1),
      reviewStage: 0,
      isArchived: false
    }));
    state.items.push(...created);

    const rawDuration = form.get("durationMinutes");
    const durationMinutes = rawDuration === "custom" ? Number(form.get("customDuration") || 0) : Number(rawDuration || 0);
    const sessionId = trimmed(form.get("sessionId"));
    if (sessionId) {
      const session = state.sessions.find(candidate => candidate.id === sessionId);
      if (session) session.studyItemId = created[0].id;
    } else if (durationMinutes > 0) {
      const endedAt = dateFromKey(studiedAtKey);
      endedAt.setHours(new Date().getHours(), new Date().getMinutes(), 0, 0);
      state.sessions.push({
        id: uid(),
        startedAt: new Date(endedAt.getTime() - durationMinutes * 60000).toISOString(),
        endedAt: endedAt.toISOString(),
        durationSeconds: durationMinutes * 60,
        studyItemId: created[0].id
      });
    }

    saveState();
    activeModal = null;
    currentView = "today";
    render();
    showToast(`${created.length}件の覚えたいことを登録しました`);
  }

  function createManualPlan(formElement) {
    const form = new FormData(formElement);
    const scheduleUnit = form.get("scheduleUnit") || "week";
    const lines = String(form.get("tasks") || "").split(/\r?\n/).map(line => line.trim()).filter(Boolean);
    const taskTitles = lines.length ? lines : ["最初の範囲を進める", "理解できたか確認する", "間違えたところを見直す"];
    const anchor = scheduleUnit === "week" ? startOfWeek() : dayStart();
    const tasks = taskTitles.map((title, index) => {
      const scheduled = new Date(anchor);
      scheduled.setDate(scheduled.getDate() + (scheduleUnit === "week" ? Math.floor(index / 3) * 7 : index));
      const inferred = inferProgress(title);
      return { id: uid(), scheduledDate: localDateKey(scheduled), title, plannedMinutes: Number(form.get("dailyMinutes") || 30), phase: /復習|見直|間違|解き直|答え合わせ/.test(title) ? "review" : "learn", progressUnit: inferred.unit, targetAmount: inferred.target, progress: 0, completedAt: null };
    });
    const plan = { id: uid(), title: trimmed(form.get("title")) || "学習計画", kind: "other", examDate: form.get("examDate"), scheduleUnit, daysPerWeek: Number(form.get("daysPerWeek") || 4), dailyMinutes: Number(form.get("dailyMinutes") || 30), strategy: null, createdAt: new Date().toISOString(), isArchived: false, tasks };
    state.plans.push(plan);
    saveState();
    activeModal = { type: "plan", planId: plan.id };
    render();
    showToast("学習計画を作りました");
  }

  function addTask(formElement) {
    const form = new FormData(formElement);
    const plan = state.plans.find(candidate => candidate.id === form.get("planId"));
    if (!plan) return;
    const inferred = inferProgress(form.get("title"));
    const unit = trimmed(form.get("progressUnit")) || inferred.unit;
    plan.tasks ||= [];
    plan.tasks.push({ id: uid(), scheduledDate: form.get("scheduledDate") || localDateKey(), title: trimmed(form.get("title")) || "やること", plannedMinutes: Number(form.get("plannedMinutes") || plan.dailyMinutes), phase: /復習|見直|間違|解き直|答え合わせ/.test(form.get("title")) ? "review" : "learn", progressUnit: unit, targetAmount: numberIn(form.get("targetAmount")) || inferred.target, progress: 0, completedAt: null });
    saveState();
    activeModal = { type: "plan", planId: plan.id };
    render();
    showToast("予定を追加しました");
  }

  function toggleTask(planId, taskId) {
    const plan = state.plans.find(candidate => candidate.id === planId);
    const task = plan?.tasks?.find(candidate => candidate.id === taskId);
    if (!task) return;
    task.completedAt = task.completedAt ? null : new Date().toISOString();
    if (task.completedAt && task.targetAmount) task.progress = Math.max(taskProgress(task), task.targetAmount);
    saveState();
    render();
  }

  function exportData() {
    const blob = new Blob([JSON.stringify({ exportedAt: new Date().toISOString(), app: "復習PWA", data: state }, null, 2)], { type: "application/json" });
    const link = document.createElement("a");
    link.href = URL.createObjectURL(blob);
    link.download = `fukushu-backup-${localDateKey()}.json`;
    link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 1000);
    showToast("バックアップを書き出しました");
  }

  async function importData(file) {
    try {
      const parsed = JSON.parse(await file.text());
      const data = parsed.data || parsed;
      if (!data || !Array.isArray(data.items) || !Array.isArray(data.sessions)) throw new Error("invalid");
      if (!confirm("現在のデータを、バックアップの内容で置き換えますか？")) return;
      state = { ...defaultState(), ...data, onboarded: true, settings: { ...defaultState().settings, ...(data.settings || {}) } };
      saveState();
      render();
      showToast("バックアップを読み込みました");
    } catch {
      showToast("このバックアップは読み込めませんでした", 3500);
    }
  }

  function copyText(text, message = "コピーしました") {
    navigator.clipboard?.writeText(text).then(() => showToast(message)).catch(() => {
      const area = document.createElement("textarea");
      area.value = text;
      area.style.position = "fixed";
      area.style.opacity = "0";
      document.body.append(area);
      area.select();
      document.execCommand("copy");
      area.remove();
      showToast(message);
    });
  }

  function isStandalone() {
    return matchMedia("(display-mode: standalone)").matches || window.navigator.standalone === true;
  }

  async function installApp() {
    if (!deferredInstallPrompt) {
      activeModal = { type: "installHelp" };
      render();
      return;
    }
    deferredInstallPrompt.prompt();
    await deferredInstallPrompt.userChoice;
    deferredInstallPrompt = null;
    render();
  }

  app.addEventListener("click", event => {
    const viewButton = event.target.closest("[data-view]");
    if (viewButton) {
      currentView = viewButton.dataset.view;
      activeModal = null;
      render();
      scrollTo({ top: 0, behavior: "instant" });
      return;
    }

    const copyButton = event.target.closest("[data-copy]");
    if (copyButton) {
      if (copyButton.dataset.copy === "review") copyText(reviewPrompt(), "復習用プロンプトをコピーしました");
      return;
    }

    const button = event.target.closest("[data-action]");
    if (!button) return;
    const action = button.dataset.action;

    if (action === "backdrop-close" && event.target !== button) return;

    switch (action) {
      case "finish-onboarding": finishOnboarding(); break;
      case "open-demo": activeModal = { type: "demo" }; render(); break;
      case "close-modal": activeModal = null; pendingPhotoData = null; render(); break;
      case "backdrop-close": activeModal = null; pendingPhotoData = null; render(); break;
      case "open-add": activeModal = { type: "add" }; pendingPhotoData = null; render(); break;
      case "start-review": startReview(); break;
      case "reveal-answer": activeModal.revealed = true; render(); break;
      case "rate-review": rateReview(button.dataset.result); break;
      case "filter-records": recordsFilter = button.dataset.filter; render(); break;
      case "open-item": activeModal = { type: "item", itemId: button.dataset.itemId }; render(); break;
      case "review-item-now": startReview([button.dataset.itemId]); break;
      case "toggle-archive": {
        const item = state.items.find(candidate => candidate.id === button.dataset.itemId);
        if (item) { item.isArchived = !item.isArchived; if (item.isArchived) item.nextReviewAt = null; else item.nextReviewAt = addDays(new Date(), 1); saveState(); activeModal = null; render(); showToast(item.isArchived ? "完了にしました" : "復習を再開しました"); }
        break;
      }
      case "delete-item": {
        if (!confirm("この記録を削除しますか？")) break;
        state.items = state.items.filter(item => item.id !== button.dataset.itemId);
        state.reviews = state.reviews.filter(review => review.studyItemId !== button.dataset.itemId);
        saveState(); activeModal = null; render(); showToast("記録を削除しました");
        break;
      }
      case "start-timer": startTimer(); break;
      case "stop-timer": stopTimer(); break;
      case "timer-add-content": activeModal = { type: "add", prefill: { durationMinutes: Math.max(1, Math.round(activeModal.durationSeconds / 60)), sessionId: activeModal.sessionId } }; render(); break;
      case "open-guide": activeModal = { type: "guide" }; render(); break;
      case "open-prompts": activeModal = { type: "prompts" }; render(); break;
      case "copy-memory-prompt": copyText(memoryPrompt(currentMemoryContext()), "覚えたいこと用プロンプトをコピーしました"); break;
      case "import-memories": importMemoriesFromAdd(); break;
      case "open-plans": activeModal = { type: "plans" }; render(); break;
      case "open-plan-choice": activeModal = { type: "planChoice" }; render(); break;
      case "open-manual-plan": activeModal = { type: "manualPlan" }; render(); break;
      case "open-ai-plan": activeModal = { type: "aiPlan" }; render(); break;
      case "copy-plan-prompt": copyText(studyPlanPrompt(), "学習計画用プロンプトをコピーしました"); break;
      case "open-plan": activeModal = { type: "plan", planId: button.dataset.planId }; render(); break;
      case "open-task": activeModal = { type: "task", planId: button.dataset.planId, taskId: button.dataset.taskId }; render(); break;
      case "back-to-plan": activeModal = { type: "plan", planId: activeModal.planId }; render(); break;
      case "toggle-task": toggleTask(button.dataset.planId, button.dataset.taskId); break;
      case "add-progress": {
        const plan = state.plans.find(candidate => candidate.id === activeModal.planId);
        const task = plan?.tasks?.find(candidate => candidate.id === activeModal.taskId);
        if (task) { task.progress = taskProgress(task) + Number(button.dataset.amount || 0); if (task.targetAmount && task.progress >= task.targetAmount) task.completedAt = task.completedAt || new Date().toISOString(); saveState(); render(); showToast(`＋${button.dataset.amount}${unitTitle(task.progressUnit)} 記録しました`); }
        break;
      }
      case "add-linked-memory": {
        const plan = state.plans.find(candidate => candidate.id === button.dataset.planId);
        activeModal = { type: "add", prefill: { linkedTaskId: button.dataset.taskId, tagName: plan?.title || "" } }; pendingPhotoData = null; render(); break;
      }
      case "open-add-task": activeModal = { type: "addTask", planId: button.dataset.planId }; render(); break;
      case "delete-plan": {
        if (!confirm("この計画と予定を削除しますか？ 勉強記録は残ります。")) break;
        state.plans = state.plans.filter(plan => plan.id !== button.dataset.planId); saveState(); activeModal = { type: "plans" }; render(); showToast("計画を削除しました"); break;
      }
      case "export-data": exportData(); break;
      case "reset-data": {
        if (!confirm("この端末の勉強記録・復習履歴・計画をすべて消しますか？ 元に戻せません。")) break;
        state = defaultState(); state.onboarded = true; saveState(); currentView = "today"; activeModal = null; render(); showToast("端末内のデータを消しました"); break;
      }
      case "install-app": installApp(); break;
      case "show-install-help": activeModal = { type: "installHelp" }; render(); break;
      case "dismiss-install": installBannerDismissed = true; render(); break;
    }
  });

  app.addEventListener("submit", event => {
    event.preventDefault();
    if (event.target.id === "search-form") {
      recordsSearch = trimmed(new FormData(event.target).get("query")) || "";
      render();
    } else if (event.target.id === "add-study-form") {
      submitStudyForm(event.target);
    } else if (event.target.id === "manual-plan-form") {
      createManualPlan(event.target);
    } else if (event.target.id === "ai-plan-form") {
      const plan = parseAIPlan(new FormData(event.target).get("planText"));
      if (!plan) { showToast("学習計画の形式を読み取れませんでした", 3600); return; }
      state.plans.push(plan); saveState(); activeModal = { type: "plan", planId: plan.id }; render(); showToast("AIの学習計画を反映しました");
    } else if (event.target.id === "add-task-form") {
      addTask(event.target);
    }
  });

  app.addEventListener("change", async event => {
    if (event.target.name === "sourceType") {
      syncAddSourceGroups();
    }
    if (event.target.name === "durationMinutes") {
      document.querySelector("#custom-duration")?.classList.toggle("hidden", event.target.value !== "custom");
    }
    if (event.target.id === "photo-input") {
      try {
        pendingPhotoData = await compressImage(event.target.files?.[0]);
        const preview = document.querySelector("#photo-preview");
        if (preview && pendingPhotoData) { preview.src = pendingPhotoData; preview.classList.remove("hidden"); }
        showToast("写真を準備しました");
      } catch { showToast("写真を読み込めませんでした", 3200); }
    }
    if (event.target.id === "backup-file" && event.target.files?.[0]) await importData(event.target.files[0]);
  });

  app.addEventListener("input", event => {
    if (event.target.id !== "bulk-memory-text") return;
    const count = parseManyReviewBlocks(event.target.value).length;
    const label = document.querySelector("#bulk-memory-count");
    if (label) {
      label.textContent = count ? `${count}件の覚えたいことを登録できます。` : "まだ形式を読み取れていません。";
      label.style.color = count ? "var(--mint)" : "var(--secondary)";
      label.style.fontWeight = count ? "750" : "400";
    }
  });

  document.addEventListener("keydown", event => {
    if (event.key === "Escape" && activeModal) { activeModal = null; render(); }
  });

  window.addEventListener("beforeinstallprompt", event => {
    event.preventDefault();
    deferredInstallPrompt = event;
    render();
  });

  window.addEventListener("appinstalled", () => {
    deferredInstallPrompt = null;
    showToast("ホーム画面に追加しました");
    render();
  });

  if ("serviceWorker" in navigator && location.protocol !== "file:") {
    window.addEventListener("load", () => navigator.serviceWorker.register("./sw.js").catch(error => console.warn("Service Worker", error)));
  }

  render();
})();
