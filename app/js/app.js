/* ===========================================================================
   IRONMAN World Championship — logica de la aplicacion
   ===========================================================================
   Renderiza los records de curso y el top 10 de cada categoria.

   Sin dependencias externas: la web funciona incluso con el DNS roto
   (accediendo por IP).
   =========================================================================== */

(function () {
  'use strict';

  /** Devuelve las iniciales de un nombre ("Paula Newby-Fraser" -> "PN"). */
  function initials(name) {
    return name
      .split(/[\s-]+/)
      .filter(Boolean)
      .slice(0, 2)
      .map(function (part) { return part.charAt(0).toUpperCase(); })
      .join('');
  }

  /** Elige una clase de degradado estable a partir del nombre. */
  function gradientClass(name) {
    var sum = 0;
    for (var i = 0; i < name.length; i++) {
      sum += name.charCodeAt(i);
    }
    return 'card__initials--' + String.fromCharCode(97 + (sum % 6));
  }

  /** Escapa el texto para insertarlo con innerHTML de forma segura. */
  function escapeHtml(text) {
    return String(text)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  /** Nombre del pais a partir del codigo de tres letras. */
  function countryName(code) {
    return COUNTRY_NAMES[code] || code;
  }

  // ---------------------------------------------------------------------------
  // Records de curso
  // ---------------------------------------------------------------------------
  var RECORD_LABELS = {
    swimmer: 'Natacion',
    biker: 'Bicicleta',
    runner: 'Carrera',
    overall: 'Total',
  };

  function renderRecords(containerId, group) {
    var container = document.getElementById(containerId);
    if (!container) { return; }

    var records = COURSE_RECORDS[group];
    var html = '';

    Object.keys(RECORD_LABELS).forEach(function (key) {
      var record = records[key];
      if (!record) { return; }

      html += '<li class="record-list__item">';
      html += '  <span class="record-list__label">' + RECORD_LABELS[key] + '</span>';
      html += '  <span class="record-list__athlete">';
      html += '    ' + escapeHtml(record.name);
      html += '    <span class="record-list__year">' + escapeHtml(countryName(record.country)) +
              ' &middot; ' + record.year + '</span>';
      html += '    <span class="record-list__time">' + escapeHtml(record.time) + '</span>';
      html += '  </span>';
      html += '</li>';
    });

    container.innerHTML = html;
  }

  // ---------------------------------------------------------------------------
  // Tarjetas de los atletas
  // ---------------------------------------------------------------------------
  function cardHtml(athlete, index) {
    var html = '';

    // --- Foto (o tarjeta de iniciales) ---
    html += '<div class="card__photo">';
    if (athlete.photo) {
      html += '  <img src="img/' + escapeHtml(athlete.photo) + '" ' +
              'alt="' + escapeHtml(athlete.name) + '" ' +
              'loading="lazy" ' +
              'onerror="this.style.display=\'none\'; ' +
              'this.parentNode.classList.add(\'card__initials--' +
              gradientClass(athlete.name).replace('card__initials--', '') + '\')">';
    } else {
      html += '  <div class="card__initials ' + gradientClass(athlete.name) + '">' +
              escapeHtml(initials(athlete.name)) + '</div>';
    }
    html += '  <div class="card__rank">';
    html += '    <span class="card__rank-number">' + (index + 1) + '</span>';
    html += '    <span class="card__rank-label">º</span>';
    html += '  </div>';
    html += '</div>';

    // --- Cuerpo ---
    html += '<div class="card__body">';
    html += '  <h3 class="card__name">' + escapeHtml(athlete.name) + '</h3>';
    html += '  <p class="card__meta">';
    html += '    <span class="card__country">' + escapeHtml(athlete.country) + '</span>';
    html += '    <span>' + escapeHtml(countryName(athlete.country)) + '</span>';
    html += '  </p>';
    html += '  <div class="card__titles">';
    html += '    <span class="card__titles-number">' + athlete.titles + '</span>';
    html += '    <span class="card__titles-label">' +
            (athlete.titles === 1 ? 'titulo' : 'titulos') + '</span>';
    html += '  </div>';

    // --- Victorias ---
    html += '  <ul class="card__wins">';
    athlete.wins.forEach(function (win) {
      html += '    <li>';
      html += '      <span class="card__wins-year">' + win.year + '</span>';
      html += '      <span class="card__wins-time">' + escapeHtml(win.time) + '</span>';
      html += '    </li>';
    });
    html += '  </ul>';

    // --- Boton ---
    html += '  <button type="button" class="card__toggle" aria-expanded="false">';
    html += '    <span class="card__toggle-text">Ver victorias</span>';
    html += '    <span class="card__chevron" aria-hidden="true">&#9662;</span>';
    html += '  </button>';

    html += '</div>';

    return html;
  }

  function renderGrid(group) {
    var grid = document.getElementById('grid');
    if (!grid) { return; }

    var athletes = group === 'women' ? WOMEN : MEN;
    var html = '';

    athletes.forEach(function (athlete, index) {
      html += '<article class="card" data-index="' + index + '">';
      html += cardHtml(athlete, index);
      html += '</article>';
    });

    grid.innerHTML = html;
  }

  // ---------------------------------------------------------------------------
  // Cifras de la cabecera
  // ---------------------------------------------------------------------------
  function renderStats() {
    var champions = document.getElementById('stat-champions');
    var titles = document.getElementById('stat-titles');

    if (!champions || !titles) { return; }

    var totalTitles = 0;
    var uniqueNames = {};

    [MEN, WOMEN].forEach(function (group) {
      group.forEach(function (athlete) {
        totalTitles += athlete.titles;
        uniqueNames[athlete.name] = true;
      });
    });

    champions.textContent = Object.keys(uniqueNames).length;
    titles.textContent = totalTitles;
  }

  // ---------------------------------------------------------------------------
  // Interaccion: pestañas y tarjetas desplegables
  // ---------------------------------------------------------------------------
  function setupTabs() {
    var tabs = document.querySelectorAll('.tab');

    Array.prototype.forEach.call(tabs, function (tab) {
      tab.addEventListener('click', function () {
        Array.prototype.forEach.call(tabs, function (other) {
          other.classList.remove('tab--active');
          other.setAttribute('aria-selected', 'false');
        });

        tab.classList.add('tab--active');
        tab.setAttribute('aria-selected', 'true');

        renderGrid(tab.getAttribute('data-group'));
      });
    });
  }

  function setupCards() {
    var grid = document.getElementById('grid');
    if (!grid) { return; }

    grid.addEventListener('click', function (event) {
      var toggle = event.target.closest('.card__toggle');
      if (!toggle) { return; }

      var card = toggle.closest('.card');
      var isOpen = card.classList.toggle('card--open');

      toggle.setAttribute('aria-expanded', isOpen ? 'true' : 'false');
      toggle.querySelector('.card__toggle-text').textContent =
        isOpen ? 'Ocultar victorias' : 'Ver victorias';
    });
  }

  // ---------------------------------------------------------------------------
  // Arranque
  // ---------------------------------------------------------------------------
  function init() {
    renderRecords('records-men', 'men');
    renderRecords('records-women', 'women');
    renderStats();
    renderGrid('men');
    setupTabs();
    setupCards();
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
