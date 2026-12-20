const search = document.querySelector("header input");
const clear = document.querySelector("#clear");
const toggle = document.querySelector("#toggle");
const articles = [...document.querySelectorAll("article")];
const links = [...document.querySelectorAll("nav a")];
const groups = document.querySelectorAll(".group");
const modules = document.querySelectorAll(".module");
const output = document.querySelector(".results output");
const optionText = articles.map((article) => article.textContent.toLowerCase());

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
  articles.forEach((article, i) => {
    article.hidden = !terms.every((term) => optionText[i].includes(term));
  });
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
    !(event.target instanceof HTMLInputElement) &&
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
    target?.closest("[hidden]") ||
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

const classQuery = document.querySelector("#class-query");
const classResults = document.querySelector("#class-results");
const classMore = document.querySelector("#class-more");
const classCount = document.querySelector("#class-count");
const classes = Object.entries(
  JSON.parse(document.querySelector("#class-data").textContent),
);
const examples = [
  "SteamButton",
  "RootMenuButton",
  "PlayButton",
  "FriendsButton",
];
classes.sort(
  ([a], [b]) => Number(examples.includes(b)) - Number(examples.includes(a)),
);
let matches = [];

function showClasses() {
  const start = classResults.childElementCount / 2;
  const limit = start || classQuery.value ? 12 : examples.length;
  const end = Math.min(start + limit, matches.length);
  for (const [name, targets] of matches.slice(start, end)) {
    const selector = document.createElement("dt");
    const mapped = document.createElement("dd");
    selector.textContent = "." + name;
    mapped.textContent = targets.map((target) => "." + target).join(", ");
    classResults.append(selector, mapped);
  }
  classCount.value = end
    ? `Showing ${end} of ${matches.length} · Selector → Steam classes`
    : "No match in this map. Try part of a name.";
  classMore.hidden = end === matches.length;
}

function findClasses() {
  const term = classQuery.value.trim().replace(/^\./, "").toLowerCase();
  matches = classes.filter(
    ([name, targets]) =>
      name.toLowerCase().includes(term) ||
      targets.some((target) => target.toLowerCase().includes(term)),
  );
  const exact = matches.findIndex(([name]) => name.toLowerCase() === term);
  if (exact > 0) matches.unshift(...matches.splice(exact, 1));
  classResults.replaceChildren();
  showClasses();
}

classQuery.addEventListener("input", findClasses);
classMore.onclick = showClasses;
findClasses();
