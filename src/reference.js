// Progressive enhancement. All entries are links even without JavaScript.
document.addEventListener("DOMContentLoaded", () => {
  const filter = document.querySelector(".qdb-filter");
  const groups = [...document.querySelectorAll("section.qdb-group")].map(section => ({
    section,
    toc: document.querySelector('#TOC a[href="#' + section.id + '"]')?.closest("li"),
    rows: [...section.querySelectorAll("tbody tr")]
  }));
  if (!filter || !groups.length) return;
  const input = filter.querySelector("input");
  const update = () => {
    const words = input.value.toLowerCase().trim().split(/\s+/);
    let total = 0;
    for (const {section, toc, rows} of groups) {
      let count = 0;
      for (const row of rows) {
        const text = row.textContent.toLowerCase();
        row.hidden = !words.every(word => text.includes(word));
        if (!row.hidden) count++;
      }
      section.hidden = !count;
      if (toc) toc.hidden = !count;
      total += count;
    }
    filter.querySelector("output").value = total === 1 ? "1 entry" : total + " entries";
  };
  input.addEventListener("input", update);
  filter.hidden = false;
  update();
});
