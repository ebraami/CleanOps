/* ==========================================================================
   BOSS — CleanOps AI Guide (auto-injecting)
   Self-injects its CSS + widget on any page that includes this script,
   greets contextually, reacts to page actions, and answers FAQs in a
   mini chat. No external dependencies, no network calls — fully offline.
   ========================================================================== */
(function () {
  "use strict";

  if (!document.body || document.getElementById("boss-widget")) return;
  const oldRoot = document.getElementById("boss-root");
  if (oldRoot) oldRoot.remove();

  // ------------------------------------------------------------------
  // 0) Detect page type for contextual behavior
  // ------------------------------------------------------------------
  const path = location.pathname;
  let pageType = "other";
  if (document.querySelector(".hero-exec")) pageType = "home";
  else if (document.querySelector(".notfound-wrap") || /404\.html$/.test(path))
    pageType = "notfound";
  else if (path.includes("/roles")) pageType = "roles";
  else if (path.includes("/download")) pageType = "download";
  else if (path.includes("/partners")) pageType = "partners";
  else if (path.includes("/support")) pageType = "support";
  else if (path.includes("/privacy")) pageType = "privacy";
  else if (path.includes("/terms")) pageType = "terms";

  const reducedMotion =
    window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  // ------------------------------------------------------------------
  // 1) Inject stylesheet (URL derived from this script's location)
  // ------------------------------------------------------------------
  const scriptEl = document.currentScript;
  if (scriptEl && scriptEl.src) {
    const cssHref = new URL("../css/boss.css", scriptEl.src).href;
    if (!document.querySelector('link[href="' + cssHref + '"]')) {
      const link = document.createElement("link");
      link.rel = "stylesheet";
      link.href = cssHref;
      document.head.appendChild(link);
    }
  }

  // ------------------------------------------------------------------
  // 2) Inject the widget markup (shared SVG helper for corner + spotlight intro)
  // ------------------------------------------------------------------
  const BOT_SVG =
    '<svg viewBox="0 0 96 96" role="img" aria-hidden="true">' +
    '<g class="boss-figure">' +
    '<line x1="48" y1="16" x2="48" y2="7" stroke="#10284B" stroke-width="3.5" stroke-linecap="round"/>' +
    '<circle class="boss-antenna-light" cx="48" cy="6" r="3.6" fill="#F58220"/>' +
    '<rect x="20" y="16" width="56" height="46" rx="16" fill="#0B1F3B" stroke="#1C3D6E" stroke-width="2.2"/>' +
    '<rect x="26" y="22" width="44" height="34" rx="11" fill="#10284B"/>' +
    '<g class="boss-eyes"><circle class="boss-eye" cx="40" cy="37" r="4.6" fill="#F58220"/><circle class="boss-eye" cx="56" cy="37" r="4.6" fill="#F58220"/></g>' +
    '<circle class="boss-blush" cx="33" cy="44" r="3" fill="#FDB372"/><circle class="boss-blush" cx="63" cy="44" r="3" fill="#FDB372"/>' +
    '<path class="boss-mouth-idle" d="M41 47c4.5 4 10.5 4 15 0" stroke="#FDB372" stroke-width="3" fill="none" stroke-linecap="round"/>' +
    '<ellipse class="boss-mouth-talk" cx="48" cy="48" rx="5" ry="4.4" fill="#FDB372"/>' +
    '<rect x="15" y="32" width="6" height="14" rx="3" fill="#1C3D6E"/><rect x="75" y="32" width="6" height="14" rx="3" fill="#1C3D6E"/>' +
    '<rect x="43" y="62" width="10" height="6" fill="#10284B"/>' +
    '<rect x="26" y="66" width="44" height="24" rx="10" fill="#0B1F3B" stroke="#1C3D6E" stroke-width="2.2"/>' +
    '<circle class="boss-chest-light" cx="48" cy="78" r="5.5" fill="#F58220"/>' +
    '<path class="boss-sparkle" d="M14 22l1.6 3.4L19 27l-3.4 1.6L14 32l-1.6-3.4L9 27l3.4-1.6z" fill="#F58220"/>' +
    '<path class="boss-sparkle" d="M82 20l1.3 2.8L86 24l-2.7 1.2L82 28l-1.3-2.8L78 24l2.7-1.2z" fill="#FDB372"/>' +
    "</g></svg>";

  const root = document.createElement("div");
  root.id = "boss-root";
  root.setAttribute("aria-live", "polite");
  root.innerHTML =
    '<button id="boss-ping" class="boss-ping" type="button" aria-label="Reopen CleanOps guide">' +
    '<svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/><circle cx="9" cy="10" r="1" fill="currentColor"/><circle cx="15" cy="10" r="1" fill="currentColor"/></svg>' +
    "</button>" +
    '<div id="boss-widget" class="boss-widget" data-mood="">' +
    '<div id="boss-bubble" class="boss-bubble" role="status">' +
    '<div class="boss-bubble-head"><span class="boss-bubble-dot" aria-hidden="true"></span><span class="boss-bubble-name">BOSS &middot; CleanOps</span></div>' +
    '<p id="boss-bubble-text" class="boss-bubble-text"></p>' +
    '<button id="boss-bubble-cta" class="boss-bubble-cta is-hidden" type="button"><span id="boss-cta-label">Ask me anything</span>' +
    '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 18l6-6-6-6"/></svg>' +
    "</button></div>" +
    '<div id="boss-chat" class="boss-chat" role="dialog" aria-modal="false" aria-label="Chat with BOSS, your CleanOps guide">' +
    '<div class="boss-chat-head">' +
    '<svg class="boss-chat-avatar" viewBox="0 0 96 96" aria-hidden="true"><circle cx="48" cy="48" r="44" fill="#10284B"/><circle cx="48" cy="48" r="34" fill="#0B1F3B"/><circle cx="38" cy="46" r="6" fill="#F58220"/><circle cx="58" cy="46" r="6" fill="#F58220"/><path d="M38 60c5 5 15 5 20 0" stroke="#FDB372" stroke-width="3.5" fill="none" stroke-linecap="round"/></svg>' +
    '<div class="boss-chat-id"><strong>BOSS</strong><span>Operations &amp; Street Sanitation Guide</span></div>' +
    '<button id="boss-chat-close" class="boss-chat-close" type="button" aria-label="Close chat"><svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18"/></svg></button>' +
    "</div>" +
    '<div id="boss-chat-log" class="boss-chat-log"></div>' +
    '<div id="boss-chat-chips" class="boss-chat-chips"></div>' +
    '<form id="boss-chat-form" class="boss-chat-form">' +
    '<input id="boss-chat-input" class="boss-chat-input" type="text" placeholder="Ask about CleanOps…" autocomplete="off"/>' +
    '<button class="boss-chat-send" type="submit" aria-label="Send message"><svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12h14M13 6l6 6-6 6"/></svg></button>' +
    "</form></div>" +
    '<button id="boss-dismiss" class="boss-dismiss" type="button" aria-label="Minimize guide"><svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18"/></svg></button>' +
    '<button id="boss-avatar" class="boss-avatar" type="button" aria-expanded="false" aria-controls="boss-chat" aria-label="Chat with BOSS, the CleanOps guide">' +
    '<span class="boss-badge is-hidden" id="boss-badge">Hi!</span>' +
    '<span class="boss-ground" aria-hidden="true"></span>' +
    BOT_SVG +
    "</button></div>";
  document.body.appendChild(root);

  // ------------------------------------------------------------------
  // 3) Grab handles
  // ------------------------------------------------------------------
  const $ = (sel, r) => (r || document).querySelector(sel);
  const widget = $("#boss-widget");
  const avatar = $("#boss-avatar");
  const eyes = widget.querySelector(".boss-eyes");
  const bubble = $("#boss-bubble");
  const bubbleText = $("#boss-bubble-text");
  const bubbleCta = $("#boss-bubble-cta");
  const ctaLabel = $("#boss-cta-label");
  const badge = $("#boss-badge");
  const chat = $("#boss-chat");
  const chatLog = $("#boss-chat-log");
  const chatForm = $("#boss-chat-form");
  const chatInput = $("#boss-chat-input");
  const chatChips = $("#boss-chat-chips");
  const closeChat = $("#boss-chat-close");
  const dismissBtn = $("#boss-dismiss");
  const ping = $("#boss-ping");

  function setMood(mood) {
    widget.setAttribute("data-mood", mood);
  }

  // ------------------------------------------------------------------
  // 4) Typewriter bubble (fixed: inserts text BEFORE the cursor span)
  // ------------------------------------------------------------------
  let typeTimer = null;
  let bubbleTimer = null;
  let typing = false;

  function typeBubble(text, ctaLabelTxt, ctaAction) {
    if (chat.classList.contains("is-open")) return;
    clearTimeout(bubbleTimer);
    if (typeTimer) {
      clearInterval(typeTimer);
      typeTimer = null;
    }
    bubble.classList.add("is-open");
    setMood("talk");
    if (ctaLabelTxt) {
      ctaLabel.textContent = ctaLabelTxt;
      bubbleCta.classList.remove("is-hidden");
      bubbleCta.onclick = ctaAction || openChat;
    } else {
      bubbleCta.classList.add("is-hidden");
      bubbleCta.onclick = null;
    }

    if (reducedMotion) {
      bubbleText.textContent = text;
      typing = false;
      setMood("");
      return;
    }
    typing = true;
    bubbleText.textContent = "";
    const cursor = document.createElement("span");
    cursor.className = "boss-cursor";
    cursor.setAttribute("aria-hidden", "true");
    bubbleText.appendChild(cursor);
    let i = 0;
    typeTimer = setInterval(() => {
      cursor.insertAdjacentText("beforebegin", text[i]);
      i++;
      if (i >= text.length) {
        clearInterval(typeTimer);
        typeTimer = null;
        typing = false;
        setMood("");
      }
    }, 17);

    bubbleTimer = setTimeout(hideBubble, 7500 + text.length * 22);
  }

  function hideBubble() {
    clearTimeout(bubbleTimer);
    if (typeTimer) {
      clearInterval(typeTimer);
      typeTimer = null;
    }
    typing = false;
    setMood("");
    bubble.classList.remove("is-open");
  }

  let sayTimer = null;
  function sayNow(text, ctaLabelTxt, ctaAction) {
    if (sessionStorage.getItem("bossDismissed") || chat.classList.contains("is-open")) return;
    clearTimeout(sayTimer);
    hideBubble();
    setMood("happy");
    sayTimer = setTimeout(() => typeBubble(text, ctaLabelTxt, ctaAction), 260);
  }

  // ------------------------------------------------------------------
  // 5) Chat panel (open / close / Escape / outside click)
  // ------------------------------------------------------------------
  function homeUrl(sub) {
    const isRoot = pageType === "home" || pageType === "notfound";
    return (isRoot ? "" : "../") + sub;
  }

  function seedChatIfEmpty() {
    if (chatLog.children.length > 0) return;
    const el = document.createElement("div");
    el.className = "boss-msg boss-msg--boss";
    el.textContent =
      "Hi — I'm BOSS, your guide to CleanOps. Pick a quick question below or ask about reporting, verification, roles, or Android requirements.";
    chatLog.appendChild(el);
  }

  function openChat() {
    widget.style.display = "";
    ping.classList.remove("is-visible");
    sessionStorage.removeItem("bossDismissed");
    seedChatIfEmpty();
    chat.classList.add("is-open");
    avatar.setAttribute("aria-expanded", "true");
    badge.classList.add("is-hidden");
    hideBubble();
    chatInput.focus();
  }

  function closeChatNow() {
    chat.classList.remove("is-open");
    avatar.setAttribute("aria-expanded", "false");
  }

  avatar.addEventListener("click", (e) => {
    e.stopPropagation();
    if (chat.classList.contains("is-open")) closeChatNow();
    else openChat();
  });
  closeChat.addEventListener("click", closeChatNow);
  ping.addEventListener("click", openChat);

  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && chat.classList.contains("is-open")) {
      closeChatNow();
      avatar.focus();
    }
  });
  document.addEventListener("click", (e) => {
    if (
      chat.classList.contains("is-open") &&
      !widget.contains(e.target) &&
      e.target !== ping
    ) {
      closeChatNow();
    }
  });

  const knowledge = [
    {
      keys: ["hello", "hi", "hey", "yo", "salam", "salaam", "good morning", "good evening"],
      exact: ["hi", "hiya", "hii", "hey", "yo"],
      ans: "Hello! I'm BOSS. Ask me about street reporting, photo verification, partner onboarding, or the Android app."
    },
    {
      keys: ["free", "cost", "price", "pricing", "paid", "fee", "subscription"],
      ans: "Reporting street waste as a resident is completely free — sign in with Google on Android and submit in seconds. Organizations coordinate onboarding directly with the CleanOps team."
    },
    {
      keys: ["need", "require", "requirement", "device", "android", "compatibility", "phone", "version", "ios", "iphone", "permission"],
      ans: "CleanOps runs on Android 7.0 or newer with a camera, location access, and standard mobile data or Wi-Fi. Release v1.0.0 is 69.2 MB — check the Download page for installation steps."
    },
    {
      keys: ["verify", "verification", "proof", "before", "after", "closed", "closure", "rework"],
      ans: "Every cleanup requires side-by-side Before & After photos approved by an operations manager before the report can close. If standards aren't met, rework is requested."
    },
    {
      keys: ["report", "photo", "submit", "citizen", "resident"],
      ans: "Citizens capture a photo, confirm the street pin on the map, and submit in seconds. CleanOps automatically prioritizes the issue and routes it to the responsible district team."
    },
    {
      keys: ["role", "partner", "crew", "ops", "operation", "company"],
      ans: "One connected platform, four tailored experiences: Citizens, Partner Companies, Operations Teams, and Field Crews. Explore each on the Platform page."
    },
    {
      keys: ["download", "app", "install", "apk", "get"],
      ans: "You can review CleanOps v1.0.0 for Android, installation instructions, permissions, and file integrity verification on the Download page."
    },
    {
      keys: ["municipal", "onboard", "municipality", "city", "district", "zone"],
      ans: "Service organizations and municipalities can partner with CleanOps to manage dedicated coverage zones, onboard crews, and monitor resolution progress from the For Partners page."
    },
    {
      keys: ["ai", "vision", "classify", "triage", "smart", "priority", "severity", "category"],
      ans: "Automated computer vision classifies six waste categories and scores urgency so high-impact street hazards reach field crews first. If analysis is unavailable, reports still route safely for manual review."
    },
    {
      keys: ["why", "clean", "trust", "account", "transparent"],
      ans: "Because clean streets are proven, not promised. Timestamped status updates and Before & After photography keep every cleanup accountable."
    },
    {
      keys: ["support", "help", "faq", "issue", "problem", "contact", "email"],
      ans: "Visit the Support page for full FAQs and our inquiry form — that is the fastest channel for pilot access, partnerships, or unusual issues."
    },
    {
      keys: ["privacy", "data", "legal", "terms", "gdpr", "location", "security"],
      ans: "CleanOps collects only what is needed to verify and resolve cleanups, using encrypted transport and restricted photo links. See the Privacy Policy and Terms of Service for full details."
    }
  ];
  const fallback = [
    "Good question — I handle the CleanOps overview here. The Support page has full answers and our inquiry form.",
    "That goes beyond my on-page guide. Try asking about reports, verification, requirements, or partners — or visit Support.",
    "I'm tuned for CleanOps essentials: reporting, photo verification, partner onboarding, and Android compatibility."
  ];

  const chipSets = {
    home: [
      "How do reports work?",
      "What is photo verification?",
      "Which roles exist?",
      "What do I need?"
    ],
    roles: ["What can citizens do?", "Who are partner companies?", "What do field crews do?", "How does ops work?"],
    download: ["Is it free?", "What do I need?", "Which roles exist?", "What is photo verification?"],
    partners: ["Who are partner companies?", "Is it free?", "How does ops work?", "What is photo verification?"],
    support: ["How do reports work?", "Contact the team", "What is photo verification?", "What do I need?"],
    privacy: ["What data is collected?", "What is photo verification?", "How do reports work?", "Contact the team"],
    terms: ["What data is collected?", "How do reports work?", "What is photo verification?", "Contact the team"],
    notfound: ["Take me home", "How do reports work?", "Where's the app?", "What is photo verification?"]
  };

  const chipActions = {
    "Take me home": () => (location.href = homeUrl("index.html")),
    "Contact the team": () => {
      const contact = document.getElementById("contact");
      if (contact && pageType === "support") {
        closeChatNow();
        contact.scrollIntoView({ behavior: "smooth" });
      } else {
        location.href = homeUrl("support/index.html#contact");
      }
    }
  };

  function addMsg(text, who) {
    const el = document.createElement("div");
    el.className = "boss-msg boss-msg--" + who;
    chatLog.appendChild(el);
    chatLog.scrollTop = chatLog.scrollHeight;
    if (who === "boss" && !reducedMotion) {
      el.classList.add("boss-msg--typing");
      el.innerHTML = "<i></i><i></i><i></i>";
      chatLog.scrollTop = chatLog.scrollHeight;
      return new Promise((res) => {
        setTimeout(() => {
          el.classList.remove("boss-msg--typing");
          el.textContent = text;
          chatLog.scrollTop = chatLog.scrollHeight;
          res();
        }, 420);
      });
    }
    el.textContent = text;
    return Promise.resolve();
  }

  async function answer(q) {
    const norm = " " + q.toLowerCase().trim() + " ";
    const hit = knowledge.find((k) =>
      k.exact && k.exact.some((w) => norm.includes(" " + w + " "))
        ? true
        : k.keys.some((key) => norm.includes(key))
    );
    await addMsg(q, "user");
    const reply = hit ? hit.ans : fallback[Math.floor(Math.random() * fallback.length)];
    setMood("happy");
    await addMsg(reply, "boss");
    setTimeout(() => setMood(""), 650);
  }

  (chipSets[pageType] || chipSets.home).forEach((c) => {
    const b = document.createElement("button");
    b.type = "button";
    b.className = "boss-chip";
    b.textContent = c;
    b.addEventListener("click", () => {
      if (chipActions[c]) chipActions[c]();
      else answer(c);
    });
    chatChips.appendChild(b);
  });

  chatForm.addEventListener("submit", (e) => {
    e.preventDefault();
    const val = chatInput.value.trim();
    if (!val) return;
    chatInput.value = "";
    answer(val);
  });

  // ------------------------------------------------------------------
  // 6) Dismiss / restore
  // ------------------------------------------------------------------
  dismissBtn.addEventListener("click", (e) => {
    e.stopPropagation();
    hideBubble();
    closeChatNow();
    widget.style.display = "none";
    ping.classList.add("is-visible");
    sessionStorage.setItem("bossDismissed", "1");
  });
  if (sessionStorage.getItem("bossDismissed")) {
    widget.style.display = "none";
    ping.classList.add("is-visible");
  }

  // ------------------------------------------------------------------
  // 7) Cinematic Spotlight Intro (homepage first load or ?intro=1)
  // ------------------------------------------------------------------
  const forceIntro = new URLSearchParams(location.search || "").get("intro") === "1";
  const shouldPlayIntro =
    pageType === "home" &&
    !reducedMotion &&
    !sessionStorage.getItem("bossDismissed") &&
    (forceIntro || !sessionStorage.getItem("bossIntroPlayed"));

  let introActive = false;

  function playSpotlightIntro() {
    introActive = true;
    sessionStorage.setItem("bossIntroPlayed", "1");
    sessionStorage.setItem("bossGreeted", "1");

    const prevOverflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    widget.classList.add("is-intro-hidden");

    const overlay = document.createElement("div");
    overlay.id = "boss-intro";
    overlay.className = "boss-intro-overlay";
    overlay.setAttribute("role", "dialog");
    overlay.setAttribute("aria-modal", "true");
    overlay.setAttribute("aria-label", "Welcome from BOSS");
    overlay.innerHTML =
      '<div class="boss-intro-backdrop" aria-hidden="true"></div>' +
      '<div class="boss-intro-beam" aria-hidden="true"></div>' +
      '<div id="boss-intro-stage" class="boss-intro-stage">' +
        '<div id="boss-intro-bubble" class="boss-intro-bubble" role="status"></div>' +
        '<div class="boss-intro-bot">' + BOT_SVG + "</div>" +
      "</div>" +
      '<button id="boss-intro-skip" class="boss-intro-skip" type="button">Skip intro</button>';
    document.body.appendChild(overlay);

    const stage = overlay.querySelector("#boss-intro-stage");
    const iBubble = overlay.querySelector("#boss-intro-bubble");
    const skipBtn = overlay.querySelector("#boss-intro-skip");

    const timers = [];
    let finished = false;
    let iTypeTimer = null;
    let flightAnim = null;

    const later = (fn, ms) => {
      const id = setTimeout(fn, ms);
      timers.push(id);
      return id;
    };

    function finishIntro(showLandingBounce) {
      if (finished) return;
      finished = true;
      timers.forEach(clearTimeout);
      if (iTypeTimer) clearInterval(iTypeTimer);
      if (flightAnim && flightAnim.cancel) flightAnim.cancel();
      document.removeEventListener("keydown", onIntroKey);

      document.body.style.overflow = prevOverflow;
      widget.classList.remove("is-intro-hidden");
      if (showLandingBounce) {
        widget.classList.add("is-landing");
        setMood("happy");
        setTimeout(() => {
          widget.classList.remove("is-landing");
          setMood("");
        }, 700);
      }
      overlay.remove();
      introActive = false;
    }

    function onIntroKey(e) {
      if (e.key === "Escape") finishIntro(false);
    }
    document.addEventListener("keydown", onIntroKey);
    skipBtn.addEventListener("click", (e) => {
      e.stopPropagation();
      finishIntro(false);
    });
    overlay.addEventListener("click", () => finishIntro(false));

    // Beat 1: Spotlight wakes up on centered BOSS
    requestAnimationFrame(() => overlay.classList.add("is-awake"));

    // Beat 2: Type "Oh finally!! Welcome"
    const line = "Oh finally!! Welcome";
    later(() => {
      if (finished) return;
      iBubble.classList.add("is-open");
      overlay.classList.add("is-talking");
      iBubble.textContent = "";
      const cursor = document.createElement("span");
      cursor.className = "boss-cursor";
      cursor.setAttribute("aria-hidden", "true");
      iBubble.appendChild(cursor);
      let idx = 0;
      iTypeTimer = setInterval(() => {
        if (finished) return clearInterval(iTypeTimer);
        cursor.insertAdjacentText("beforebegin", line[idx]);
        idx++;
        if (idx >= line.length) {
          clearInterval(iTypeTimer);
          iTypeTimer = null;
          overlay.classList.remove("is-talking");
          overlay.classList.add("is-happy");
        }
      }, 42);
    }, 520);

    // Beat 3: Light up the whole page + parabolic jump down-right into #boss-avatar
    later(() => {
      if (finished) return;
      iBubble.classList.remove("is-open");
      overlay.classList.remove("is-happy");
      overlay.classList.add("is-lighting");

      const src = stage.getBoundingClientRect();
      const dst = avatar.getBoundingClientRect();
      const dx = (dst.left + dst.width / 2) - (src.left + src.width / 2);
      const dy = (dst.top + dst.height / 2) - (src.top + src.height / 2);
      const scaleEnd = dst.width / src.width;

      if (stage.animate) {
        flightAnim = stage.animate(
          [
            { transform: "translate(-50%, -50%) translate(0px, 0px) scale(1) rotate(0deg)", offset: 0 },
            { transform: "translate(-50%, -50%) translate(" + (dx * 0.28) + "px, " + (-Math.max(85, window.innerHeight * 0.14)) + "px) scale(0.92) rotate(-10deg)", offset: 0.34 },
            { transform: "translate(-50%, -50%) translate(" + (dx * 0.72) + "px, " + (dy * 0.42 - 42) + "px) scale(" + ((1 + scaleEnd) * 0.46) + ") rotate(10deg)", offset: 0.7 },
            { transform: "translate(-50%, -50%) translate(" + dx + "px, " + dy + "px) scale(" + scaleEnd + ") rotate(0deg)", offset: 1 }
          ],
          { duration: 920, easing: "cubic-bezier(0.32, 0.08, 0.24, 1)", fill: "forwards" }
        );
        flightAnim.onfinish = () => finishIntro(true);
      } else {
        later(() => finishIntro(true), 700);
      }
      // Safety cap so the overlay can never stay stuck
      later(() => finishIntro(true), 1150);
    }, 2400);
  }

  // Contextual greeting (once per browser session, skipped if spotlight intro played)
  const greetings = {
    home: "Hi! I'm BOSS, your CleanOps guide. Scroll down to explore the workflow or ask me anything.",
    roles: "Four experiences, one connected workflow. Click me if you want a quick summary of any role.",
    download: "CleanOps v1.0.0 runs on Android 7.0 or newer. Expand the integrity panel below if your IT team needs the checksum.",
    partners: "Explore how districts and sanitation companies launch dedicated coverage zones with CleanOps.",
    support: "Browse the FAQ below or submit an inquiry — I'm here if you want instant answers too.",
    privacy: "A plain-language overview of how CleanOps handles account details, location pins, and cleanup photos.",
    terms: "Clear rules covering responsible reporting, partner operations, and assistive AI analysis.",
    notfound: "That page couldn't be found — let me take you straight back to the homepage."
  };

  if (shouldPlayIntro) {
    playSpotlightIntro();
  } else if (!sessionStorage.getItem("bossGreeted") && !sessionStorage.getItem("bossDismissed")) {
    setTimeout(() => {
      const cta = pageType === "notfound" ? "Take me home" : "Ask a question";
      const act = pageType === "notfound" ? () => (location.href = homeUrl("index.html")) : openChat;
      typeBubble(greetings[pageType] || greetings.home, cta, act);
      sessionStorage.setItem("bossGreeted", "1");
    }, 1100);
  }

  // ------------------------------------------------------------------
  // 8) Context-aware scroll narration (homepage)
  // ------------------------------------------------------------------
  if (pageType === "home") {
    const zones = [
      { sel: ".hero-exec", text: "Drag the boulevard slider to inspect a verified Before & After cleanup." },
      { sel: ".pillars-offset", text: "Four core pillars: automated triage, zone routing, verified proof, and accountability." },
      { sel: "#how-it-works", text: "Four disciplined stages — capture, assess, dispatch, and verify." },
      { sel: ".role-tabs", parentSection: true, text: "Switch tabs to preview Citizens, Partner Companies, Operations, and Field Crews." },
      { sel: "#verified-impact", text: "Every cleanup closes only after Before & After photo approval." },
      { sel: ".cta-panel", text: "Ready to explore? Review the Android release or connect your organization.", cta: "Download App", ctaSel: '.cta-panel a.btn-primary[href*="download"]' }
    ];
    const spoken = new Set();

    function zoneAt() {
      const mid = window.scrollY + window.innerHeight * 0.52;
      for (const z of zones) {
        const raw = document.querySelector(z.sel);
        if (!raw) continue;
        const el = z.parentSection && raw.closest("section") ? raw.closest("section") : raw;
        const top = el.getBoundingClientRect().top + window.scrollY;
        if (mid >= top - 40 && mid <= top + el.offsetHeight + 40) return z;
      }
      return null;
    }

    let throttle = false;
    window.addEventListener(
      "scroll",
      () => {
        if (throttle) return;
        throttle = true;
        setTimeout(() => {
          throttle = false;
          if (introActive || typing || sessionStorage.getItem("bossDismissed") || chat.classList.contains("is-open")) return;
          const z = zoneAt();
          if (!z || spoken.has(z.sel)) return;
          spoken.add(z.sel);
          const ctaEl = z.ctaSel ? document.querySelector(z.ctaSel) : null;
          typeBubble(
            z.text,
            z.cta || "",
            z.cta && ctaEl ? () => ctaEl.click() : null
          );
        }, 200);
      },
      { passive: true }
    );
  }

  // ------------------------------------------------------------------
  // 9) React to interactions (debounced so hover doesn't spam)
  // ------------------------------------------------------------------
  let lastReactAt = 0;
  function reactOnce(text, minGap) {
    if (introActive) return;
    const now = Date.now();
    if (now - lastReactAt < (minGap || 3500)) return;
    lastReactAt = now;
    sayNow(text);
  }

  document.querySelectorAll("[data-ba-slider] .ba-range").forEach((r) => {
    r.addEventListener("change", () =>
      reactOnce("Sharp comparison — side-by-side proof is required before any report closes.", 2800)
    );
  });

  document.querySelectorAll(".role-tab").forEach((tab) => {
    tab.addEventListener("click", () =>
      reactOnce("Each role opens inside the same CleanOps platform with focused tools.", 2400)
    );
  });

  document
    .querySelectorAll('a.btn-primary[href*="download"]')
    .forEach((a) =>
      a.addEventListener("mouseenter", () =>
        reactOnce("Head to Download for v1.0.0 details, permissions, and file verification.", 6000)
      )
    );
  document
    .querySelectorAll('a.btn-primary[href*="partners"]')
    .forEach((a) =>
      a.addEventListener("mouseenter", () =>
        reactOnce("Explore partner onboarding and dedicated zone coverage.", 6000)
      )
    );

  // ------------------------------------------------------------------
  // 10) Mouse-tracking eyes
  // ------------------------------------------------------------------
  if (!reducedMotion && eyes) {
    let raf = 0;
    window.addEventListener(
      "mousemove",
      (e) => {
        cancelAnimationFrame(raf);
        raf = requestAnimationFrame(() => {
          const cx = window.innerWidth / 2;
          const cy = window.innerHeight / 2;
          const dx = (e.clientX - cx) / cx;
          const dy = (e.clientY - cy) / cy;
          const x = Math.max(-1, Math.min(1, dx)) * 2.6;
          const y = Math.max(-1, Math.min(1, dy)) * 2.6;
          eyes.style.transform = "translate(" + x + "px," + y + "px)";
        });
        armBadge();
      },
      { passive: true }
    );
  }

  // ------------------------------------------------------------------
  // 11) Idle "Hi!" badge
  // ------------------------------------------------------------------
  let badgeTimer;
  function armBadge() {
    clearTimeout(badgeTimer);
    badgeTimer = setTimeout(() => {
      if (
        !sessionStorage.getItem("bossDismissed") &&
        !chat.classList.contains("is-open") &&
        !bubble.classList.contains("is-open")
      ) {
        badge.classList.remove("is-hidden");
      }
    }, 9000);
  }
  window.addEventListener("scroll", armBadge, { passive: true });
  armBadge();
})();
