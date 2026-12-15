(function () {
  "use strict";

  var REPO_URL = "https://github.com/RameevCollege/kernel_valley";

  var SPRINTS = [
    {
      id: "index",
      short: "Хаб",
      code: "Портал",
      title: "Хаб спринтов · Kernel Valley",
      subtitle: "Дорожная карта, прогресс ДЗ и база знаний студии",
      date: "2026",
      href: "index.html",
      status: "hub",
      keywords: "главная хаб портал дорожная карта студия kernel valley",
      sections: [
        { href: "#sprints-list", label: "Все спринты" },
        { href: "#studio-stack", label: "Стек и репозиторий" },
        { href: "#resources", label: "Инструменты" }
      ]
    },
    {
      id: "sprint1",
      short: "Спринт 1",
      code: "01",
      title: "Старт студии и концепт игры",
      subtitle: "Команда из 12 человек, 4 отдела и генератор промпта MVP",
      date: "03.11.2026",
      href: "sprint1.html",
      status: "completed",
      keywords: "старт концепт команда отделы роли промпт mvp liquid glass андроид ферма",
      sections: [
        { href: "#concept", label: "Концепт" },
        { href: "#roster", label: "Отделы (12)" },
        { href: "#tasks", label: "ТЗ недели" },
        { href: "#prompt-builder", label: "Промпт MVP" },
        { href: "#roadmap", label: "План" }
      ]
    },
    {
      id: "sprint2",
      short: "Спринт 2",
      code: "02",
      title: "Питчинг MVP и магия Git",
      subtitle: "Таймер питча, 2D Pixel-Art Top-Down и 4 мультика про Git",
      date: "10.11.2026",
      href: "sprint2.html",
      status: "completed",
      keywords: "питчинг таймер pixel art top-down git github мультики словарь тренажер",
      sections: [
        { href: "#sec-pitch", label: "Питчинг" },
        { href: "#sec-cartoons", label: "Мультики Git" },
        { href: "#sec-dictionary", label: "Словарь" },
        { href: "#sec-sandbox", label: "Тренажёр и ДЗ" }
      ]
    },
    {
      id: "sprint3",
      short: "Спринт 3",
      code: "03",
      title: "Ветки Git и VS Code + Kilo Code",
      subtitle: "Карта веток, вайб-кодинг в VS Code и гайд по моделям 2026",
      date: "17.11.2026",
      href: "sprint3.html",
      status: "archived",
      keywords: "ветки git vs code kilo code вайб-кодинг модели ии архив отделы",
      sections: [
        { href: "#hero", label: "Фокус" },
        { href: "#checklist", label: "Чек-лист" },
        { href: "#branches", label: "Карта веток" },
        { href: "#vibecoding", label: "VS Code + Kilo" },
        { href: "#tasks", label: "Отделы" },
        { href: "#ai-guide", label: "Гайд по ИИ" }
      ]
    },
    {
      id: "sprint4",
      short: "Спринт 4",
      code: "04",
      title: "От VS Code до личной ветки",
      subtitle: "Личные ветки с фамилиями, коммиты и 7 шагов настройки Git",
      date: "24.11.2026",
      href: "sprint4.html",
      status: "completed",
      keywords: "личные ветки фамилия коммит push diff source control kilo code дз",
      sections: [
        { href: "#results", label: "Итоги" },
        { href: "#homework", label: "ДЗ · 7 шагов" },
        { href: "#setup", label: "Настройка" },
        { href: "#prompts", label: "Промпты" },
        { href: "#workflow", label: "Git-процесс" },
        { href: "#help", label: "Помощь" }
      ]
    },
    {
      id: "sprint5",
      short: "Спринт 5",
      code: "05",
      title: "Переезд на Godot 4, MCP и Repomix",
      subtitle: "Godot MCP, экономия токенов через Repomix и творческая неделя",
      date: "01.12.2026",
      href: "sprint5.html",
      status: "completed",
      keywords: "godot 4 mcp repomix токены repomixignore gitignore todo goal английский chat on steroids дз ветки merge",
      sections: [
        { href: "#results", label: "Итоги" },
        { href: "#homework", label: "ДЗ · 6 шагов" },
        { href: "#repomix", label: "Repomix и токены" },
        { href: "#prompts", label: "Промпты и CLI" },
        { href: "#tools", label: "Инструменты" },
        { href: "#creative", label: "Творческое ДЗ" }
      ]
    },
    {
      id: "sprint6",
      short: "Спринт 6",
      code: "06",
      title: "Звук и графика для Godot, Docker и Caddy",
      subtitle: "От генерации ассетов до запуска сервиса в контейнерах",
      date: "Декабрь 2026",
      href: "sprint6.html",
      status: "completed",
      keywords: "звук stable audio open diffusion pony yiffymix flux lora пиксели спрайты ии агент godot docker compose контейнеры сети caddy nginx",
      sections: [
        { href: "#audio", label: "Звук" },
        { href: "#sd", label: "Stable Diffusion" },
        { href: "#flux", label: "FLUX и пиксели" },
        { href: "#agent", label: "Агент и Godot" },
        { href: "#docker", label: "Docker" },
        { href: "#caddy", label: "Caddy и nginx" },
        { href: "#practice", label: "Практика" }
      ]
    },
    {
      id: "sprint7",
      short: "Спринт 7",
      code: "07",
      title: "Фабрика AI-ассетов: Stable Audio и YiffyMix",
      subtitle: "Теория диффузии, RTX 5060 Ti, GPU-арбитр, 21 FX, чиби-спрайты и Google Colab",
      date: "15.12.2026",
      href: "sprint7.html",
      status: "active",
      keywords: "stable audio open 1.0 yiffymix v52 v62 sdxl rtx 5060 ti vram gpu арбитр google colab t4 промпты чиби спрайты портреты wav qc diffusers",
      sections: [
        { href: "#theory", label: "Железо и арбитр" },
        { href: "#diffusion", label: "Теория диффузии" },
        { href: "#audio", label: "21 FX-звук" },
        { href: "#graphics", label: "Портреты и спрайты" },
        { href: "#reproduce", label: "Colab и ПК" },
        { href: "#prompts", label: "Промпты" },
        { href: "#practice", label: "Практикум" }
      ]
    }
  ];

  window.KV_SPRINTS = SPRINTS;

  var ICONS = {
    search: '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/></svg>',
    github: '<svg width="15" height="15" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 2C6.48 2 2 6.58 2 12.26c0 4.54 2.87 8.39 6.84 9.75.5.09.68-.22.68-.49 0-.24-.01-.88-.01-1.73-2.78.62-3.37-1.37-3.37-1.37-.45-1.18-1.11-1.5-1.11-1.5-.91-.64.07-.63.07-.63 1 .07 1.53 1.06 1.53 1.06.89 1.57 2.34 1.12 2.91.85.09-.66.35-1.12.63-1.37-2.22-.26-4.56-1.14-4.56-5.06 0-1.12.39-2.03 1.03-2.75-.1-.26-.45-1.3.1-2.71 0 0 .84-.28 2.75 1.05A9.35 9.35 0 0 1 12 6.84c.85 0 1.71.12 2.51.35 1.91-1.33 2.75-1.05 2.75-1.05.55 1.41.2 2.45.1 2.71.64.72 1.03 1.63 1.03 2.75 0 3.93-2.34 4.8-4.57 5.05.36.32.68.94.68 1.9 0 1.37-.01 2.48-.01 2.82 0 .27.18.59.69.49A10.26 10.26 0 0 0 22 12.26C22 6.58 17.52 2 12 2Z"/></svg>',
    menu: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" aria-hidden="true"><path d="M4 7h16M4 12h16M4 17h16"/></svg>',
    close: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" aria-hidden="true"><path d="M18 6 6 18M6 6l12 12"/></svg>',
    up: '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m18 15-6-6-6 6"/></svg>'
  };

  function detectPageId() {
    var attr = document.body && document.body.getAttribute("data-kv-page");
    if (attr) return attr;
    var path = (window.location.pathname || "").toLowerCase();
    for (var i = 0; i < SPRINTS.length; i++) {
      if (path.indexOf(SPRINTS[i].href) !== -1) return SPRINTS[i].id;
    }
    return "index";
  }

  function buildSearchIndex() {
    var items = [];
    SPRINTS.forEach(function (s) {
      items.push({
        title: s.id === "index" ? s.title : "Спринт " + s.code + " · " + s.title,
        desc: s.subtitle + (s.date ? " (" + s.date + ")" : ""),
        tag: s.id === "index" ? "Портал" : (s.status === "active" ? "Активный" : "Спринт " + s.code),
        href: s.href,
        haystack: (s.title + " " + s.subtitle + " " + s.keywords + " " + s.short + " " + s.date).toLowerCase()
      });
      if (s.sections && s.id !== "index") {
        s.sections.forEach(function (sec) {
          items.push({
            title: sec.label + " — " + s.short,
            desc: s.title,
            tag: "Раздел",
            href: s.href + sec.href,
            haystack: (sec.label + " " + s.title + " " + s.short + " " + s.keywords).toLowerCase()
          });
        });
      }
    });
    return items;
  }

  function initShell() {
    var pageId = detectPageId();
    var currentIndex = SPRINTS.findIndex(function (s) { return s.id === pageId; });
    if (currentIndex === -1) currentIndex = 0;
    var current = SPRINTS[currentIndex];

    // Preserve any page-specific header widgets marked with data-kv-slot-source
    var slotSource = document.querySelector("[data-kv-slot-source]");
    if (slotSource && slotSource.parentNode) {
      slotSource.parentNode.removeChild(slotSource);
    }

    // Build skip link + reading progress bar
    var skip = document.createElement("a");
    skip.href = "#kv-main";
    skip.className = "kv-skip-link";
    skip.textContent = "Перейти к содержимому";

    var progressTrack = document.createElement("div");
    progressTrack.className = "kv-progress-track";
    progressTrack.setAttribute("aria-hidden", "true");
    progressTrack.innerHTML = '<div class="kv-progress-fill" id="kv-progress-fill"></div>';

    // Build global header
    var header = document.createElement("header");
    header.className = "kv-header";
    header.id = "kv-global-header";

    var navHtml = SPRINTS.map(function (s) {
      var isCur = s.id === current.id;
      var dot = s.status === "active" ? '<span class="kv-dot" aria-hidden="true"></span>' : "";
      var label = s.id === "index" ? "Хаб" : s.short;
      return (
        '<a class="kv-nav-link" href="' + s.href + '"' +
        (isCur ? ' aria-current="page"' : "") +
        ' title="' + s.title + (s.date ? " (" + s.date + ")" : "") + '">' +
        dot + label + "</a>"
      );
    }).join("");

    var drawerHtml = SPRINTS.map(function (s) {
      var isCur = s.id === current.id;
      var badge = s.status === "active" ? " · Активный" : "";
      return (
        '<a class="kv-drawer-link" href="' + s.href + '"' +
        (isCur ? ' aria-current="page"' : "") + ">" +
        "<span>" + (s.id === "index" ? "Хаб всех спринтов" : "Спринт " + s.code + ": " + s.title) + "</span>" +
        '<span class="kv-drawer-date">' + s.date + badge + "</span>" +
        "</a>"
      );
    }).join("");

    var subbarHtml = "";
    if (current.id !== "index" && current.sections && current.sections.length) {
      var secLinks = current.sections.map(function (sec) {
        return '<a class="kv-sec-link" href="' + sec.href + '">' + sec.label + "</a>";
      }).join("");
      subbarHtml =
        '<div class="kv-subbar">' +
          '<div class="kv-container kv-subbar-inner">' +
            '<div class="kv-subbar-left">' +
              '<nav class="kv-crumb" aria-label="Хлебные крошки">' +
                '<a href="index.html">Хаб</a>' +
                '<span class="kv-crumb-sep" aria-hidden="true">/</span>' +
                '<span class="kv-crumb-cur">Спринт ' + current.code + ' · ' + current.date + '</span>' +
              "</nav>" +
              '<nav class="kv-sections" aria-label="Разделы страницы">' + secLinks + "</nav>" +
            "</div>" +
            '<div class="kv-page-slot" id="kv-page-slot"></div>' +
          "</div>" +
        "</div>";
    }

    header.innerHTML =
      '<div class="kv-container">' +
        '<div class="kv-header-main">' +
          '<a class="kv-brand" href="index.html" aria-label="Kernel Valley — На главную (Хаб спринтов)">' +
            '<span class="kv-logo" aria-hidden="true"><span>ЦКР</span></span>' +
            '<span class="kv-brand-meta">' +
              '<span class="kv-brand-kicker">Колледж им. Б. Рамеева · Инди-студия</span>' +
              '<span class="kv-brand-title">Kernel Valley: Урожай багов</span>' +
            "</span>" +
          "</a>" +
          '<nav class="kv-nav" aria-label="Навигация по спринтам">' + navHtml + "</nav>" +
          '<div class="kv-utils">' +
            '<button type="button" class="kv-btn-util" id="kv-open-search" aria-label="Поиск по спринтам (Ctrl+K)">' +
              ICONS.search +
              '<span class="kv-btn-label-desktop">Поиск</span>' +
              '<span class="kv-kbd">Ctrl K</span>' +
            "</button>" +
            '<a class="kv-btn-util" href="' + REPO_URL + '" target="_blank" rel="noopener noreferrer" aria-label="Репозиторий на GitHub">' +
              ICONS.github +
              '<span class="kv-btn-label-desktop">GitHub</span>' +
            "</a>" +
            '<button type="button" class="kv-burger" id="kv-burger" aria-expanded="false" aria-controls="kv-drawer" aria-label="Открыть меню спринтов">' +
              ICONS.menu +
            "</button>" +
          "</div>" +
        "</div>" +
      "</div>" +
      subbarHtml +
      '<div class="kv-drawer" id="kv-drawer" aria-label="Мобильное меню">' +
        '<div class="kv-container kv-drawer-list">' + drawerHtml + "</div>" +
      "</div>";

    // Mount header at top of body (replace placeholder if present)
    var headerMount = document.getElementById("kv-header-mount");
    if (headerMount) {
      headerMount.replaceWith(header);
    } else {
      document.body.insertBefore(header, document.body.firstChild);
    }
    document.body.insertBefore(progressTrack, document.body.firstChild);
    document.body.insertBefore(skip, document.body.firstChild);

    // Move preserved page-specific widget into subbar slot
    if (slotSource) {
      var slot = document.getElementById("kv-page-slot");
      if (slot) {
        slotSource.removeAttribute("data-kv-slot-source");
        slot.appendChild(slotSource);
      }
    }

    // Ensure main landmark has id="kv-main"
    var mainEl = document.querySelector("main") || document.querySelector("section");
    if (mainEl && !mainEl.id) {
      mainEl.id = "kv-main";
    } else if (mainEl && mainEl.id !== "kv-main") {
      skip.href = "#" + mainEl.id;
    }

    // Build Prev / Next sprint pager on sprint pages
    var pager = null;
    if (current.id !== "index") {
      var prev = currentIndex > 1 ? SPRINTS[currentIndex - 1] : SPRINTS[0];
      var next = currentIndex < SPRINTS.length - 1 ? SPRINTS[currentIndex + 1] : null;
      pager = document.createElement("nav");
      pager.className = "kv-pager";
      pager.setAttribute("aria-label", "Переход между спринтами");
      pager.innerHTML =
        '<div class="kv-pager-grid">' +
          '<a class="kv-pager-card" href="' + prev.href + '">' +
            '<span class="kv-pager-label">← ' + (prev.id === "index" ? "К порталу" : "Предыдущий спринт") + "</span>" +
            '<span class="kv-pager-title">' + (prev.id === "index" ? "Хаб всех спринтов" : "Спринт " + prev.code + " · " + prev.title) + "</span>" +
            '<span class="kv-pager-sub">' + prev.subtitle + "</span>" +
          "</a>" +
          (next
            ? '<a class="kv-pager-card is-next" href="' + next.href + '">' +
                '<span class="kv-pager-label">Следующий спринт →</span>' +
                '<span class="kv-pager-title">Спринт ' + next.code + " · " + next.title + "</span>" +
                '<span class="kv-pager-sub">' + next.subtitle + "</span>" +
              "</a>"
            : '<a class="kv-pager-card is-next" href="index.html">' +
                '<span class="kv-pager-label">Вы на актуальном спринте</span>' +
                '<span class="kv-pager-title">Вернуться в хаб студии →</span>' +
                '<span class="kv-pager-sub">Все ' + (SPRINTS.length - 1) + ' спринтов, статус ДЗ и база знаний</span>' +
              "</a>") +
        "</div>";
    }

    // Build unified footer
    var footer = document.createElement("footer");
    footer.className = "kv-footer";
    var footerLinks = SPRINTS.map(function (s) {
      var isCur = s.id === current.id;
      return '<a href="' + s.href + '"' + (isCur ? ' aria-current="page"' : "") + ">" + s.short + "</a>";
    }).join("");

    footer.innerHTML =
      '<div class="kv-container kv-footer-grid">' +
        '<div class="kv-footer-brand">' +
          '<span class="kv-footer-badge">ЦКР</span>' +
          '<span>Инди-студия Колледжа им. Башира Рамеева · Kernel Valley</span>' +
        "</div>" +
        '<div class="kv-footer-links">' +
          footerLinks +
          '<a href="' + REPO_URL + '" target="_blank" rel="noopener noreferrer">GitHub ↗</a>' +
          '<button type="button" class="kv-footer-top" id="kv-scroll-top" aria-label="Вернуться наверх">' + ICONS.up + " Наверх</button>" +
        "</div>" +
      "</div>";

    var footerMount = document.getElementById("kv-footer-mount");
    if (footerMount) {
      if (pager) footerMount.parentNode.insertBefore(pager, footerMount);
      footerMount.replaceWith(footer);
    } else {
      if (pager) document.body.appendChild(pager);
      document.body.appendChild(footer);
    }

    // Build Search / Command Palette Modal
    var modalBackdrop = document.createElement("div");
    modalBackdrop.className = "kv-modal-backdrop";
    modalBackdrop.id = "kv-search-modal";
    modalBackdrop.setAttribute("role", "dialog");
    modalBackdrop.setAttribute("aria-modal", "true");
    modalBackdrop.setAttribute("aria-label", "Быстрый поиск по спринтам");
    modalBackdrop.innerHTML =
      '<div class="kv-modal">' +
        '<div class="kv-modal-head">' +
          ICONS.search +
          '<input type="search" class="kv-modal-input" id="kv-search-input" placeholder="Найти спринт, тему, инструмент (Godot, Repomix, Git, MCP)..." autocomplete="off">' +
          '<button type="button" class="kv-btn-util" id="kv-close-search" aria-label="Закрыть поиск">Esc</button>' +
        "</div>" +
        '<div class="kv-modal-results" id="kv-search-results"></div>' +
        '<div class="kv-modal-foot">' +
          '<span>↑↓ навигация · Enter открыть</span>' +
          '<span>Kernel Valley · ' + (SPRINTS.length - 1) + ' спринтов</span>' +
        "</div>" +
      "</div>";
    document.body.appendChild(modalBackdrop);

    // Interactive behavior: Mobile burger menu
    var burger = document.getElementById("kv-burger");
    var drawer = document.getElementById("kv-drawer");
    if (burger && drawer) {
      burger.addEventListener("click", function () {
        var open = drawer.classList.toggle("is-open");
        burger.setAttribute("aria-expanded", String(open));
        burger.innerHTML = open ? ICONS.close : ICONS.menu;
      });
    }

    // Scroll to top
    var topBtn = document.getElementById("kv-scroll-top");
    if (topBtn) {
      topBtn.addEventListener("click", function () {
        window.scrollTo({ top: 0, behavior: "smooth" });
      });
    }

    // Reading progress bar
    var progressFill = document.getElementById("kv-progress-fill");
    function updateScrollProgress() {
      if (!progressFill) return;
      var doc = document.documentElement;
      var scrollTop = window.scrollY || doc.scrollTop || 0;
      var maxScroll = Math.max(1, doc.scrollHeight - doc.clientHeight);
      var pct = Math.min(100, Math.max(0, (scrollTop / maxScroll) * 100));
      progressFill.style.width = pct.toFixed(1) + "%";
    }
    window.addEventListener("scroll", updateScrollProgress, { passive: true });
    updateScrollProgress();

    // Active section highlight in subbar
    var secLinksEls = Array.from(document.querySelectorAll(".kv-sec-link"));
    if (secLinksEls.length && "IntersectionObserver" in window) {
      var targetMap = new Map();
      secLinksEls.forEach(function (link) {
        var id = link.getAttribute("href").slice(1);
        var target = document.getElementById(id);
        if (target) targetMap.set(target, link);
      });
      if (targetMap.size) {
        var observer = new IntersectionObserver(function (entries) {
          entries.forEach(function (entry) {
            if (entry.isIntersecting) {
              secLinksEls.forEach(function (l) { l.classList.remove("is-active"); });
              var activeLink = targetMap.get(entry.target);
              if (activeLink) activeLink.classList.add("is-active");
            }
          });
        }, { rootMargin: "-25% 0px -60% 0px", threshold: 0 });
        targetMap.forEach(function (_, el) { observer.observe(el); });
      }
    }

    // Search palette logic
    var searchIndex = buildSearchIndex();
    var searchInput = document.getElementById("kv-search-input");
    var searchResults = document.getElementById("kv-search-results");
    var selectedIdx = 0;
    var filtered = searchIndex.slice(0, 8);

    function renderSearch(query) {
      var q = (query || "").trim().toLowerCase();
      filtered = q
        ? searchIndex.filter(function (item) { return item.haystack.indexOf(q) !== -1; }).slice(0, 10)
        : searchIndex.filter(function (item) { return item.tag !== "Раздел"; });
      selectedIdx = 0;

      if (!filtered.length) {
        searchResults.innerHTML = '<div class="kv-modal-empty">Ничего не найдено по запросу «' + q.replace(/</g, "&lt;") + '». Попробуйте: Godot, Repomix, Git, Kilo Code, MCP.</div>';
        return;
      }

      searchResults.innerHTML = filtered.map(function (item, idx) {
        return (
          '<a class="kv-modal-item' + (idx === 0 ? " is-selected" : "") + '" href="' + item.href + '" data-idx="' + idx + '">' +
            '<span><span class="kv-modal-item-title">' + item.title + '</span><span class="kv-modal-item-desc">' + item.desc + "</span></span>" +
            '<span class="kv-modal-tag">' + item.tag + "</span>" +
          "</a>"
        );
      }).join("");
    }

    function openSearch() {
      modalBackdrop.classList.add("is-open");
      renderSearch(searchInput.value);
      setTimeout(function () { searchInput.focus(); searchInput.select(); }, 20);
    }

    function closeSearch() {
      modalBackdrop.classList.remove("is-open");
    }

    document.getElementById("kv-open-search").addEventListener("click", openSearch);
    document.getElementById("kv-close-search").addEventListener("click", closeSearch);
    modalBackdrop.addEventListener("click", function (e) {
      if (e.target === modalBackdrop) closeSearch();
    });
    searchInput.addEventListener("input", function () { renderSearch(searchInput.value); });

    document.addEventListener("keydown", function (e) {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        if (modalBackdrop.classList.contains("is-open")) closeSearch();
        else openSearch();
        return;
      }
      if (e.key === "Escape") {
        if (modalBackdrop.classList.contains("is-open")) closeSearch();
        if (drawer && drawer.classList.contains("is-open")) {
          drawer.classList.remove("is-open");
          burger.setAttribute("aria-expanded", "false");
          burger.innerHTML = ICONS.menu;
        }
        return;
      }
      if (!modalBackdrop.classList.contains("is-open") || !filtered.length) return;
      if (e.key === "ArrowDown" || e.key === "ArrowUp") {
        e.preventDefault();
        selectedIdx = (selectedIdx + (e.key === "ArrowDown" ? 1 : -1) + filtered.length) % filtered.length;
        var items = searchResults.querySelectorAll(".kv-modal-item");
        items.forEach(function (el, i) { el.classList.toggle("is-selected", i === selectedIdx); });
        if (items[selectedIdx]) items[selectedIdx].scrollIntoView({ block: "nearest" });
      } else if (e.key === "Enter" && filtered[selectedIdx]) {
        e.preventDefault();
        window.location.href = filtered[selectedIdx].href;
      }
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", initShell);
  } else {
    initShell();
  }
})();
