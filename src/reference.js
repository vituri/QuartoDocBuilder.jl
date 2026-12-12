// Keep the index usable as plain linked tables with JavaScript disabled.
document.addEventListener("DOMContentLoaded", () => {
  const filter = document.querySelector(".qdb-filter");
  const sections = [...document.querySelectorAll("section.qdb-group")];
  if (!filter || !sections.length) return;

  const input = filter.querySelector("input");
  const jump = filter.querySelector("select");
  const toc = document.querySelector("#TOC");
  const groups = sections.map(section => {
    const title = section.querySelector("h2").textContent.trim();
    const option = new Option(title, section.id);
    jump.add(option);
    return {
      section, option,
      link: toc?.querySelector('a[href$="#' + section.id + '"]')?.closest("li"),
      rows: [...section.querySelectorAll("tbody tr")].map(row => ({
        row, text: (title + " " + row.textContent).toLowerCase()
      }))
    };
  });

  // Use a compact group picker only when Quarto hides the table of contents.
  const layout = () => {
    jump.hidden = jump.disabled || groups.length < 2 || !!toc?.getClientRects().length;
  };
  jump.addEventListener("change", () => {
    if (jump.value) window.location.hash = jump.value;
    jump.value = "";
  });
  window.addEventListener("resize", layout);
  const update = () => {
    const words = input.value.toLowerCase().trim().split(/\s+/);
    let total = 0;
    for (const {section, link, option, rows} of groups) {
      let count = 0;
      for (const {row, text} of rows) {
        row.hidden = !words.every(word => text.includes(word));
        if (!row.hidden) count++;
      }
      section.hidden = !count;
      option.hidden = !count;
      option.disabled = !count;
      if (link) link.hidden = !count;
      total += count;
    }
    jump.disabled = !total;
    if (toc) toc.hidden = !total;
    filter.querySelector("output").value = total === 1 ? "1 entry" : total + " entries";
    layout();
  };
  input.addEventListener("input", update);
  filter.hidden = false;
  update();
});
