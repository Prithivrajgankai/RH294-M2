(function () {
  var TOTAL_SECONDS = 4 * 60 * 60; // 4 Hours
  var STORAGE_KEY = 'ex294_mock2_end_time';

  function getEndTime() {
    var saved = localStorage.getItem(STORAGE_KEY);
    if (!saved) {
      var end = Date.now() + TOTAL_SECONDS * 1000;
      localStorage.setItem(STORAGE_KEY, String(end));
      return end;
    }
    return parseInt(saved, 10);
  }

  function formatTime(sec) {
    if (sec < 0) sec = 0;
    var h = Math.floor(sec / 3600);
    var m = Math.floor((sec % 3600) / 60);
    var s = sec % 60;
    return String(h).padStart(2, '0') + ':' +
           String(m).padStart(2, '0') + ':' +
           String(s).padStart(2, '0');
  }

  function lockExam() {
    var overlay = document.getElementById('expired-overlay');
    if (overlay) overlay.classList.add('active');
    var links = document.querySelectorAll('.q-item a, .setup-bar a');
    links.forEach(function (a) {
      a.removeAttribute('href');
      a.style.pointerEvents = 'none';
      a.style.opacity = '0.4';
    });
    var inputs = document.querySelectorAll('input[type="checkbox"]');
    inputs.forEach(function (cb) { cb.disabled = true; });
  }

  function updateTimer() {
    var display = document.getElementById('exam-timer');
    var box = document.getElementById('timer-box');
    var remaining = Math.floor((getEndTime() - Date.now()) / 1000);

    if (display) display.textContent = formatTime(remaining);

    if (box) {
      box.classList.remove('warning', 'danger');
      if (remaining <= 900 && remaining > 300) {
        box.classList.add('warning'); // Last 15 mins
      } else if (remaining <= 300) {
        box.classList.add('danger'); // Last 5 mins
      }
    }

    if (remaining <= 0) {
      if (display) display.textContent = '00:00:00';
      lockExam();
      // Attempt to auto-close window if opened via script
      try { window.close(); } catch (e) {}
      return false;
    }
    return true;
  }

  document.addEventListener('DOMContentLoaded', function () {
    updateTimer();
    var interval = setInterval(function () {
      if (!updateTimer()) clearInterval(interval);
    }, 1000);

    // Persist checkbox state for index.html
    var checkboxes = document.querySelectorAll('.q-item input[type="checkbox"]');
    if (checkboxes.length > 0) {
      var updateProgress = function () {
        var done = 0;
        checkboxes.forEach(function (cb) {
          var item = cb.closest('.q-item');
          if (cb.checked) {
            done++;
            if (item) item.classList.add('completed');
          } else {
            if (item) item.classList.remove('completed');
          }
        });
        var pct = Math.round((done / checkboxes.length) * 100);
        var fill = document.getElementById('progress-fill');
        var label = document.getElementById('progress-text');
        if (fill) fill.style.width = pct + '%';
        if (label) label.textContent = done + ' / ' + checkboxes.length + ' Completed (' + pct + '%)';
      };

      checkboxes.forEach(function (cb) {
        var key = 'ex294_mock2_q_' + cb.dataset.qid;
        if (localStorage.getItem(key) === '1') cb.checked = true;
        cb.addEventListener('change', function () {
          localStorage.setItem(key, cb.checked ? '1' : '0');
          updateProgress();
        });
      });
      updateProgress();
    }
  });
})();
