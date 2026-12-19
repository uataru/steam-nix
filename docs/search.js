const search = document.querySelector("input");
const clear = document.querySelector("#clear");
const toggle = document.querySelector("#toggle");
const articles = [...document.querySelectorAll("article")];
const links = [...document.querySelectorAll("nav a")];
const groups = document.querySelectorAll(".group");
const modules = document.querySelectorAll(".module");
const output = document.querySelector("output");

function highlight() {
  const visible = articles.filter((a) => !a.hidden);
  const atEnd =
    window.scrollY > 0 &&
    window.scrollY + innerHeight >= document.documentElement.scrollHeight - 2;
  const active = atEnd
    ? visible.at(-1)
    : (visible.filter((a) => a.getBoundingClientRect().top <= 110).at(-1) ??
      visible[0]);
  for (const link of links) {
    if (link.hash === "#" + active?.id)
      link.setAttribute("aria-current", "location");
    else link.removeAttribute("aria-current");
  }
}

function filter() {
  const terms = search.value.toLowerCase().trim().split(/\s+/);
  for (const article of articles) {
    const text = article.textContent.toLowerCase();
    article.hidden = !terms.every((term) => text.includes(term));
  }
  for (const link of links)
    link.hidden = document.getElementById(link.hash.slice(1)).hidden;
  for (const group of groups)
    group.hidden = !group.querySelector("a:not([hidden])");
  for (const section of modules)
    section.hidden = !section.querySelector(".group:not([hidden])");
  const count = articles.filter((a) => !a.hidden).length;
  output.value = count + (count === 1 ? " option" : " options");
  document.querySelector("#empty").hidden = count !== 0;
  clear.hidden = !search.value;
  document.querySelector(".intro").hidden = !!search.value;
  window.scrollTo(0, 0);
  highlight();
}

search.addEventListener("input", filter);
clear.onclick = () => {
  search.value = "";
  filter();
  search.focus();
};
toggle.onclick = () =>
  toggle.setAttribute(
    "aria-expanded",
    toggle.getAttribute("aria-expanded") !== "true",
  );
document.addEventListener("keydown", (event) => {
  if (
    event.key === "/" &&
    event.target !== search &&
    !event.ctrlKey &&
    !event.metaKey
  ) {
    event.preventDefault();
    search.focus();
    search.select();
  }
  if (event.key === "Escape" && event.target === search) clear.click();
});
for (const link of links)
  link.onclick = () => toggle.setAttribute("aria-expanded", "false");
for (const button of document.querySelectorAll(".example button")) {
  button.onclick = async () => {
    const code = button.parentElement.querySelector("code");
    try {
      await navigator.clipboard.writeText(code.textContent);
      button.textContent = "Copied";
    } catch {
      const range = document.createRange();
      range.selectNodeContents(code);
      const selection = window.getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      button.textContent = "Selected";
    }
    setTimeout(() => (button.textContent = "Copy"), 1800);
  };
}
function revealTarget() {
  const target = document.getElementById(location.hash.slice(1));
  if (target?.id === "installation") target.open = true;
  if (
    target?.hidden ||
    (["#top", "#installation"].includes(location.hash) && search.value)
  ) {
    search.value = "";
    filter();
    target?.scrollIntoView();
  }
}
revealTarget();
window.addEventListener("hashchange", revealTarget);
window.addEventListener("scroll", highlight, { passive: true });
highlight();
