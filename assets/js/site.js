// Copy buttons on command blocks, and the Valjean Pro waitlist form, which
// posts to a Loops form endpoint (Loops sends any confirmation email).
(function () {
  document.querySelectorAll('button.copy').forEach(function (b) {
    b.addEventListener('click', function () {
      if (!navigator.clipboard) return;
      navigator.clipboard.writeText(b.dataset.copy).then(function () {
        b.textContent = 'Copied';
        setTimeout(function () { b.textContent = 'Copy'; }, 1500);
      });
    });
  });

  var form = document.getElementById('pro-waitlist');
  if (!form) return;
  var email = form.querySelector('input[name="email"]');
  var notes = form.querySelector('textarea[name="notes"]');
  var button = form.querySelector('button[type="submit"]');
  var msg = form.querySelector('.form-msg');
  var CONTACT = 'Email info@newclarity.net and we’ll add you by hand.';

  function store(k, v) {
    try {
      if (v === undefined) return localStorage.getItem(k);
      localStorage.setItem(k, v);
    } catch (e) { return null; }
  }
  function say(text, kind) {
    msg.textContent = text;
    msg.className = 'form-msg' + (kind ? ' is-' + kind : '');
  }
  function enc(k, v) { return encodeURIComponent(k) + '=' + encodeURIComponent(v); }

  form.addEventListener('submit', function (e) {
    e.preventDefault();
    var value = email.value.trim();
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value)) {
      say('Please enter a valid email address.', 'error');
      email.focus();
      return;
    }
    // Honeypot: bots fill every field. Pretend it worked.
    if (form.querySelector('input[name="website"]').value) {
      say('Thanks! You’re on the list.', 'ok');
      form.reset();
      return;
    }
    if (form.dataset.ready !== 'true') {
      say('The waitlist isn’t open yet. ' + CONTACT, 'error');
      return;
    }
    // Loops' own embed allows one signup per browser per minute; do the same.
    var KEY = 'loops-form-timestamp';
    var now = Date.now();
    var last = Number(store(KEY)) || 0;
    if (last && now - last < 60000) {
      say('Too many signups from here just now. Please try again in a minute.', 'error');
      return;
    }
    store(KEY, String(now));

    var picked = Array.prototype.map.call(
      form.querySelectorAll('input[name="feature"]:checked'),
      function (c) { return c.value; });
    var parts = [
      enc('userGroup', form.querySelector('input[name="userGroup"]').value),
      enc('mailingLists', form.querySelector('input[name="mailingLists"]').value),
      enc('email', value)
    ];
    // Shared properties: the prefix says which form wrote the value.
    var PREFIX = 'valjean-pro: ';
    if (form.dataset.interestsProp && picked.length) parts.push(enc(form.dataset.interestsProp, PREFIX + picked.join(',')));
    if (form.dataset.notesProp && notes.value.trim()) parts.push(enc(form.dataset.notesProp, PREFIX + notes.value.trim()));

    button.disabled = true;
    say('Sending…');
    fetch(form.action, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: parts.join('&')
    })
      .then(function (res) {
        if (res.status === 429) throw new Error('Too many signups from here just now. Please try again in a minute.');
        return res.json().catch(function () { return {}; }).then(function (data) {
          if (!res.ok || data.success === false) throw new Error(data.message || 'Something went wrong. Please try again.');
        });
      })
      .then(function () {
        say('Thanks! You’re on the Valjean Pro waitlist.', 'ok');
        form.reset();
      })
      .catch(function (err) {
        store(KEY, ''); // a failed try shouldn't lock the form for a minute
        say(err instanceof TypeError || !err.message ? 'We couldn’t reach our email service. ' + CONTACT : err.message, 'error');
      })
      .finally(function () { button.disabled = false; });
  });
})();
