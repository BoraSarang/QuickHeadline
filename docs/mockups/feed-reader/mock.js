/* QuickNihongo mockup helper — theme/lang/clean + mockbar active state.
   로컬 전용, 외부 요청 없음. */
(function () {
  var q = new URLSearchParams(location.search);
  var theme = q.get("theme") === "dark" ? "dark" : "light";
  var lang = q.get("lang") === "en" ? "en" : "ko";
  document.documentElement.setAttribute("data-theme", theme);
  document.documentElement.lang = lang;
  if (q.get("clean") === "1") document.body.classList.add("clean");

  function applyLang() {
    document.querySelectorAll("[data-en][data-ko]").forEach(function (el) {
      var v = el.getAttribute("data-" + lang);
      if (v != null) el.textContent = v;
    });
  }

  function markLinks() {
    var here = (location.pathname.split("/").pop() || "index.html");
    document.querySelectorAll(".mockbar a").forEach(function (a) {
      var href = a.getAttribute("href") || "";
      if (href === here) a.classList.add("on");
    });
    document.querySelectorAll(".mockbar a[data-q]").forEach(function (a) {
      if (q.get(a.getAttribute("data-q")) === a.getAttribute("data-v")) a.classList.add("on");
    });
  }

  function init() {
    applyLang();
    markLinks();
    var state = q.get("state");
    if (state) document.body.setAttribute("data-state", state);
  }

  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", init);
  else init();
})();
