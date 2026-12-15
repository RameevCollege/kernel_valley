(function () {
  "use strict";

  var toastEl = document.getElementById("toast");
  var toastTimer = null;

  function showToast(msg) {
    if (!toastEl) return;
    toastEl.textContent = msg;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () {
      toastEl.textContent = "";
    }, 2200);
  }

  // Copy buttons
  document.querySelectorAll("[data-copy]").forEach(function (btn) {
    btn.addEventListener("click", function () {
      var id = btn.getAttribute("data-copy");
      var target = document.getElementById(id);
      if (!target) return;
      var text = target.textContent.trim();
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(function () {
          showToast("Скопировано в буфер обмена");
        });
      } else {
        var ta = document.createElement("textarea");
        ta.value = text;
        document.body.appendChild(ta);
        ta.select();
        document.execCommand("copy");
        document.body.removeChild(ta);
        showToast("Скопировано");
      }
    });
  });

  // Tab groups (e.g. Colab vs Local PC, Prompt categories)
  document.querySelectorAll("[data-tab-group]").forEach(function (group) {
    var groupName = group.getAttribute("data-tab-group");
    var btns = group.querySelectorAll("[data-tab]");
    var panels = document.querySelectorAll('[data-tab-panel="' + groupName + '"]');

    btns.forEach(function (btn) {
      btn.addEventListener("click", function () {
        var val = btn.getAttribute("data-tab");
        btns.forEach(function (b) {
          b.classList.toggle("is-active", b === btn);
          b.setAttribute("aria-selected", b === btn ? "true" : "false");
        });
        panels.forEach(function (p) {
          p.classList.toggle("is-active", p.getAttribute("data-tab-id") === val);
        });
      });
    });
  });

  // Before / After Godot screenshot toggle
  var baImg = document.getElementById("ba-img");
  var baCap = document.getElementById("ba-caption");
  var baBtns = document.querySelectorAll("[data-ba]");
  var baMeta = {
    before: {
      src: "assets/sprint7/img/godot_before.webp",
      alt: "Скриншот Godot 4.7 до исправления: портрет 1024x1024 на тёмном фоне выглядит как квадратная наклейка",
      cap: "ДО: 1024×1024 портрет с тёмным фоном, просто сжатый до 32×32 — на карте видна тёмная квадратная рамка, а мелкие детали сливаются."
    },
    after: {
      src: "assets/sprint7/img/godot_after.webp",
      alt: "Скриншот Godot 4.7 после исправления: чиби-спрайт 64x64 с прозрачным фоном чётко читается на тайлмапе",
      cap: "ПОСЛЕ: полноростовой чиби-спрайт сгенерирован на белом фоне, фон удалён flood-fill алгоритмом в альфа-канал — силуэт героя чётко читается на сетке."
    }
  };

  baBtns.forEach(function (btn) {
    btn.addEventListener("click", function () {
      var mode = btn.getAttribute("data-ba");
      if (!baMeta[mode] || !baImg || !baCap) return;
      baImg.src = baMeta[mode].src;
      baImg.alt = baMeta[mode].alt;
      baCap.textContent = baMeta[mode].cap;
      baBtns.forEach(function (b) {
        b.classList.toggle("is-active", b === btn);
      });
    });
  });

  // Persistent student checklist
  var STORAGE_KEY = "kv-sprint7-checklist";
  var boxes = Array.prototype.slice.call(document.querySelectorAll("#s7-checklist input[type='checkbox']"));
  var bar = document.getElementById("s7-progress");
  var countEl = document.getElementById("s7-count");

  function loadChecks() {
    try {
      var saved = JSON.parse(localStorage.getItem(STORAGE_KEY) || "[]");
      if (Array.isArray(saved)) {
        boxes.forEach(function (cb, idx) {
          cb.checked = Boolean(saved[idx]);
        });
      }
    } catch (e) {}
    updateChecks();
  }

  function updateChecks() {
    var states = boxes.map(function (cb) { return Boolean(cb.checked); });
    var doneCount = states.filter(Boolean).length;
    if (bar) {
      bar.max = boxes.length;
      bar.value = doneCount;
    }
    if (countEl) {
      countEl.textContent = doneCount + " / " + boxes.length + " готово";
    }
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(states));
    } catch (e) {}
  }

  boxes.forEach(function (cb) {
    cb.addEventListener("change", updateChecks);
  });
  loadChecks();
})();
