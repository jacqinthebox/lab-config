/* sendfile UI logic. Talks only to the backend API. */
"use strict";

const status = document.getElementById("status");
const note = document.getElementById("note");

function human(size) {
  if (size < 1024) return size + " B";
  const units = ["KB", "MB", "GB"];
  let value = size;
  for (const unit of units) {
    value /= 1024;
    if (value < 1024 || unit === "GB") return value.toFixed(1) + " " + unit;
  }
}

async function loadLimit() {
  const response = await fetch("/api/limit");
  const body = await response.json();
  if (!response.ok) {
    note.textContent = "Key Vault not reachable: " + body.error;
    note.className = "error";
    return;
  }
  document.getElementById("limit").textContent =
    "Limit: " + human(body.limitBytes) + ".";
}

async function loadFiles() {
  const body = document.querySelector("#files tbody");
  body.textContent = "";
  const response = await fetch("/api/files");
  const payload = await response.json();
  if (!response.ok) {
    note.textContent = "PostgreSQL not reachable: " + payload.error;
    note.className = "error";
    return;
  }
  if (!payload.files.length) {
    const row = body.insertRow();
    row.innerHTML = '<td colspan="4">none yet</td>';
    return;
  }
  for (const file of payload.files) {
    const row = body.insertRow();
    row.innerHTML =
      "<td><code></code></td><td></td><td></td>" +
      '<td><button type="button">delete</button></td>';
    row.cells[0].textContent = file.name;
    row.cells[1].textContent = human(file.size || 0);
    row.cells[2].textContent = file.uploadedAt || "?";
    row.cells[3].firstElementChild.addEventListener("click", () =>
      remove(file.name)
    );
  }
}

async function upload(file) {
  status.className = "";
  status.textContent = "Sending " + file.name + "...";
  const response = await fetch(
    "/api/files?name=" + encodeURIComponent(file.name),
    { method: "POST", body: file }
  );
  const payload = await response.json().catch(() => ({}));
  if (!response.ok) {
    status.className = "error";
    status.textContent = "Failed: " + (payload.error || response.status);
    return;
  }
  status.className = "ok";
  status.textContent = "Stored, sha256 " + payload.sha256.slice(0, 12) + ".";
  await loadFiles();
}

async function remove(name) {
  const response = await fetch("/api/files/" + encodeURIComponent(name), {
    method: "DELETE",
  });
  if (!response.ok) {
    const payload = await response.json().catch(() => ({}));
    status.className = "error";
    status.textContent = "Delete failed: " + (payload.error || response.status);
    return;
  }
  await loadFiles();
}

const input = document.getElementById("file");
const drop = document.getElementById("drop");

document.getElementById("pick").addEventListener("click", () => input.click());
input.addEventListener("change", () => {
  if (input.files[0]) upload(input.files[0]);
});
drop.addEventListener("dragover", (event) => {
  event.preventDefault();
  drop.classList.add("over");
});
drop.addEventListener("dragleave", () => drop.classList.remove("over"));
drop.addEventListener("drop", (event) => {
  event.preventDefault();
  drop.classList.remove("over");
  const file = event.dataTransfer.files[0];
  if (file) upload(file);
});

loadLimit().then(loadFiles);
