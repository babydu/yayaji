// 版本信息前端补丁：页面里的静态文案是给无 JS 的爬虫兜底，这里在加载后同步为 version.json 的内容。
(function () {
  "use strict";

  function setText(selector, text) {
    if (!text) return;
    document.querySelectorAll(selector).forEach(function (node) {
      node.textContent = text;
    });
  }

  function setHref(selector, url) {
    if (!url) return;
    document.querySelectorAll(selector).forEach(function (node) {
      node.setAttribute("href", url);
    });
  }

  fetch("version.json", { cache: "no-cache" })
    .then(function (res) {
      if (!res.ok) throw new Error("version.json " + res.status);
      return res.json();
    })
    .then(function (data) {
      if (!data || !data.version) return;
      setText("[data-version]", "v" + data.version);
      setText("[data-version-plain]", data.version);
      setText("[data-apk-size]", data.apk_size_label);
      setText("[data-apk-name]", data.apk_name);
      setHref("[data-download-link]", data.download_url);
    })
    .catch(function () {
      // 拉取失败时保留 HTML 中的静态版本信息，不做任何替换。
    });
})();
