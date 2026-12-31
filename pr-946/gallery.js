// The gallery's list of programs, from apps.json beside the page
// (scripts/web-site.sh writes it from apps/apps.json, publishable entries
// only; docs/adr/1550-*.md). The first featured entry is the hero, the rest a
// grid. Text goes in as text, never as markup.
(function () {
  'use strict';
  var status = document.getElementById('status');

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls)
      e.className = cls;
    if (text)
      e.textContent = text;
    return e;
  }

  function card(app, heading, cls) {
    var c = el('article', 'card' + cls);
    var h = el(heading, '', app.title);
    h.id = 'app-' + app.name;
    c.setAttribute('aria-labelledby', h.id);
    c.appendChild(h);
    if (app.picture) {
      var pic = el('img', 'picture');
      pic.src = 'apps/' + app.name + '/picture.png';
      pic.alt = app.picture.alt;
      c.appendChild(pic);
    }
    c.appendChild(el('p', '', app.description));
    var play = el('a', 'play', (app.action || 'Play') + ' ' + app.title);
    play.href = 'apps/' + app.name + '/';
    play.dataset.app = app.name;
    c.appendChild(play);
    if (app.credit) {
      // a program by somebody else: author, repository, the pinned commit if it has one, and the licence text
      var cr = el('p', 'meta credit');
      cr.appendChild(document.createTextNode('By ' + app.credit.author + '. Source: '));
      var u = el('a', '', app.credit.repo.replace(/^https:\/\//, ''));
      u.href = app.credit.repo;
      cr.appendChild(u);
      if (app.credit.commit) {
        cr.appendChild(document.createTextNode(' at commit '));
        var cm = el('a', '', String(app.credit.commit).slice(0, 7));
        cm.href = app.credit.repo + '/tree/' + app.credit.commit;
        cr.appendChild(cm);
      }
      cr.appendChild(document.createTextNode(', ' + (app.credit.changes || 'unmodified') + ', compiled by QBooster. '));
      var lt = el('a', '', 'Licence text');
      lt.href = 'apps/' + app.name + '/LICENSE.txt';
      cr.appendChild(lt);
      cr.appendChild(document.createTextNode('.'));
      c.appendChild(cr);
    }
    if (app.built) {
      // a program built here from a repository of its own: the commit it was built from
      var bp = el('p', 'meta built');
      bp.appendChild(document.createTextNode('Built from commit '));
      var bc = el('a', '', String(app.built.commit).slice(0, 7));
      bc.href = app.built.repo + '/tree/' + app.built.commit;
      bp.appendChild(bc);
      bp.appendChild(document.createTextNode(' of ' + app.built.repo.replace(/^https:\/\/github\.com\//, '') + '.'));
      c.appendChild(bp);
    }
    if (app.licence && app.licence.url) {
      var m = el('p', 'meta');
      m.appendChild(document.createTextNode('Licence: '));
      var l = el('a', '', app.licence.text);
      // the IDE's notices are in ide/, which a preview in pr-N/ takes from the site around it
      l.href = (/^ide\//.test(app.licence.url) && /\/pr-\d+\/[^\/]*$/.test(location.pathname) ? '../' : '') + app.licence.url;
      m.appendChild(l);
      c.appendChild(m);
    }
    return c;
  }

  fetch('apps.json').then(function (r) {
    if (!r.ok)
      throw new Error('HTTP ' + r.status);
    return r.json();
  }).then(function (data) {
    var apps = data.apps || [];
    if (!apps.length)
      throw new Error('no programs listed');
    var hero = apps.find(function (a) { return a.featured; }) || apps[0];
    var featured = document.getElementById('featured');
    featured.setAttribute('aria-labelledby', 'app-' + hero.name);
    featured.appendChild(card(hero, 'h2', ' hero'));
    featured.hidden = false;
    var rest = apps.filter(function (a) { return a !== hero; });
    if (rest.length) {
      var list = document.getElementById('list');
      rest.forEach(function (a) {
        var li = el('li');
        li.appendChild(card(a, 'h3', ''));
        list.appendChild(li);
      });
      document.getElementById('others').hidden = false;
    }
    status.hidden = true;
    document.documentElement.dataset.ready = '1';
  }).catch(function (e) {
    status.textContent = 'The list of programs could not be loaded (' + e.message + ').';
  });
})();
