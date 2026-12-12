// 国内加速下载入口的前端门槛。
//
// 注意：这只是纯前端的一次性验证，用来挡掉直接抓取和随手盗链的爬虫/脚本，
// 不能防有心人（域名和文件地址在浏览器里始终可见），因此不要当成安全机制宣传。
// 镜像地址不写进 HTML 和 version.json，这里用 base64 分片拼出主机名，
// 文件名则沿用页面上已同步的 APK 名，避免在静态文件里留下明文下载地址。
(function () {
  "use strict";

  var HOST_PARTS = ["Zm94enp6", "c2l0ZQ=="]; // foxzzz + site
  var STORE_KEY = "yayaji.cnDownload.unlocked";

  function targetUrl() {
    var node = document.querySelector("[data-apk-name]");
    var name = node ? node.textContent.trim() : "";
    if (!/\.apk$/.test(name)) return "";
    var host = HOST_PARTS.map(function (part) {
      return atob(part);
    }).join(".");
    return "https://" + host + "/" + name;
  }

  function unlocked() {
    try {
      return window.sessionStorage.getItem(STORE_KEY) === "1";
    } catch (err) {
      return false;
    }
  }

  function remember() {
    try {
      window.sessionStorage.setItem(STORE_KEY, "1");
    } catch (err) {
      /* 隐私模式下 sessionStorage 可能不可用，忽略即可 */
    }
  }

  function go(url) {
    if (url) window.location.href = url;
  }

  function newQuestion() {
    var a = Math.floor(Math.random() * 7) + 3; // 3-9
    var b = Math.floor(Math.random() * 7) + 2; // 2-8
    if (Math.random() < 0.4) {
      if (b > a) {
        var tmp = a;
        a = b;
        b = tmp;
      }
      return { text: a + " − " + b + " = ?", answer: a - b };
    }
    return { text: a + " + " + b + " = ?", answer: a + b };
  }

  function attr(node, name, fallback) {
    var value = node.getAttribute(name);
    return value && value.trim() ? value.trim() : fallback;
  }

  function buildGate(trigger) {
    var text = {
      title: attr(trigger, "data-gate-title", "Fast download"),
      desc: attr(trigger, "data-gate-desc", ""),
      label: attr(trigger, "data-gate-label", "Answer"),
      submit: attr(trigger, "data-gate-submit", "Verify and download"),
      cancel: attr(trigger, "data-gate-cancel", "Cancel"),
      error: attr(trigger, "data-gate-error", "Wrong answer, please try again."),
      note: attr(trigger, "data-gate-note", "")
    };

    var gate = document.createElement("div");
    gate.className = "gate";
    gate.hidden = true;
    gate.innerHTML =
      '<div class="gate-panel" role="dialog" aria-modal="true" aria-labelledby="gate-title" aria-describedby="gate-desc">' +
      '<h2 id="gate-title"></h2>' +
      '<p class="gate-desc" id="gate-desc"></p>' +
      '<form class="gate-form" novalidate>' +
      '<p class="gate-question"><span></span><strong></strong></p>' +
      '<label class="gate-label" for="gate-answer"></label>' +
      '<input class="gate-input" id="gate-answer" type="text" inputmode="numeric" autocomplete="off" required>' +
      '<p class="gate-error" role="alert" hidden></p>' +
      '<div class="gate-actions">' +
      '<button class="btn btn-ghost" type="button" data-gate-cancel></button>' +
      '<button class="btn btn-primary" type="submit"></button>' +
      "</div>" +
      '<p class="gate-note"></p>' +
      "</form>" +
      "</div>";

    gate.querySelector("#gate-title").textContent = text.title;
    gate.querySelector("#gate-desc").textContent = text.desc;
    gate.querySelector(".gate-label").textContent = text.label;
    gate.querySelector("[data-gate-cancel]").textContent = text.cancel;
    gate.querySelector('button[type="submit"]').textContent = text.submit;
    gate.querySelector(".gate-error").textContent = text.error;
    gate.querySelector(".gate-note").textContent = text.note;
    document.body.appendChild(gate);

    var panel = gate.querySelector(".gate-panel");
    var form = gate.querySelector("form");
    var input = gate.querySelector(".gate-input");
    var error = gate.querySelector(".gate-error");
    var questionValue = gate.querySelector(".gate-question strong");
    var cancelBtn = gate.querySelector("[data-gate-cancel]");
    var current = newQuestion();
    var attempts = 0;
    var lastFocused = null;

    function paint() {
      questionValue.textContent = current.text;
      input.value = "";
    }

    function open() {
      lastFocused = document.activeElement;
      error.hidden = true;
      paint();
      gate.hidden = false;
      document.documentElement.style.overflow = "hidden";
      input.focus();
    }

    function close() {
      gate.hidden = true;
      document.documentElement.style.overflow = "";
      if (lastFocused && lastFocused.focus) lastFocused.focus();
    }

    cancelBtn.addEventListener("click", close);

    gate.addEventListener("mousedown", function (event) {
      if (!panel.contains(event.target)) close();
    });

    document.addEventListener("keydown", function (event) {
      if (gate.hidden) return;
      if (event.key === "Escape") {
        event.preventDefault();
        close();
        return;
      }
      if (event.key === "Tab") {
        var focusables = panel.querySelectorAll("input, button");
        if (!focusables.length) return;
        var first = focusables[0];
        var last = focusables[focusables.length - 1];
        if (event.shiftKey && document.activeElement === first) {
          event.preventDefault();
          last.focus();
        } else if (!event.shiftKey && document.activeElement === last) {
          event.preventDefault();
          first.focus();
        }
      }
    });

    form.addEventListener("submit", function (event) {
      event.preventDefault();
      var value = input.value.replace(/[^0-9-]/g, "");
      if (value !== "" && Number(value) === current.answer) {
        remember();
        close();
        go(targetUrl());
        return;
      }
      attempts += 1;
      error.hidden = false;
      if (attempts >= 2) {
        current = newQuestion();
        questionValue.textContent = current.text;
      }
      input.value = "";
      input.focus();
    });

    return { open: open, close: close };
  }

  document.querySelectorAll("[data-cn-download]").forEach(function (trigger) {
    var gate = buildGate(trigger);
    trigger.hidden = false;
    trigger.addEventListener("click", function (event) {
      event.preventDefault();
      if (unlocked()) {
        go(targetUrl());
        return;
      }
      gate.open();
    });
  });
})();
