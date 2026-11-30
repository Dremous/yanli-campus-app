// 本地模拟正方教务系统，仅用于端到端联调（不对外网提供服务）
const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const querystring = require('querystring');

const { publicKey, privateKey } = crypto.generateKeyPairSync('rsa', { modulusLength: 1024 });
const jwk = publicKey.export({ format: 'jwk' });
const modulus = Buffer.from(jwk.n, 'base64url').toString('base64');
const exponent = Buffer.from(jwk.e, 'base64url').toString('base64');
const scheduleHtml = fs.readFileSync(path.join(__dirname, '..', 'test', 'fixtures', 'schedule.html'), 'utf8');

const termStart = new Date(2026, 8, 14); // 2026-09-14 周一
const pad = (n) => (n < 10 ? `0${n}` : `${n}`);
const fmt = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;

function calendarHtml() {
  const rows = [`<tr><td>周次</td><td>周一</td><td>周二</td><td>周三</td><td>周四</td><td>周五</td><td>周六</td><td>周日</td></tr>`];
  for (let w = 1; w <= 20; w++) {
    const cells = [`<td>第${w}周</td>`];
    for (let d = 0; d < 7; d++) {
      const date = new Date(termStart.getTime());
      date.setDate(date.getDate() + (w - 1) * 7 + d);
      cells.push(`<td>${fmt(date)}</td>`);
    }
    rows.push(`<tr>${cells.join('')}</tr>`);
  }
  return `<!DOCTYPE html><html><head><title>2026-2027学年第一学期校历</title></head><body>
    <div class="panel-heading">2026-2027学年第一学期校历</div>
    <table class="table">${rows.join('')}</table></body></html>`;
}

const server = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://127.0.0.1');
  const cookie = req.headers.cookie || '';
  const logged = /JSESSIONID=demo/.test(cookie);

  const send = (status, body, headers = {}) => {
    res.writeHead(status, { 'Content-Type': 'text/html; charset=utf-8', ...headers });
    res.end(body);
  };

  if (url.pathname === '/jwglxt/xtgl/login_slogin.html' && req.method === 'GET') {
    return send(200, `<!DOCTYPE html><html><body>
      <form id="loginForm" action="/jwglxt/xtgl/login_slogin.html" method="post">
        <input type="hidden" name="csrftoken" value="csrf-demo"/>
        <input type="hidden" name="language" value="zh_CN"/>
        <input type="hidden" name="ydType" value=""/>
        <input name="yhm"/><input name="mm"/>
      </form><div id="tips"></div></body></html>`);
  }

  if (url.pathname === '/jwglxt/xtgl/login_getPublicKey.html') {
    return send(200, JSON.stringify({ modulus, exponent }), { 'Content-Type': 'application/json; charset=utf-8' });
  }

  if (url.pathname === '/jwglxt/xtgl/login_slogin.html' && req.method === 'POST') {
    let body = '';
    req.on('data', (c) => { body += c; });
    req.on('end', () => {
      const form = querystring.parse(body);
      let password = '';
      try {
        const plain = crypto.privateDecrypt(
          { key: privateKey, padding: crypto.constants.RSA_PKCS1_PADDING },
          Buffer.from(String(form.mm || ''), 'base64')
        );
        password = plain.toString('utf8');
      } catch (_) { /* ignore */ }
      if (String(form.yhm) !== '20230001' || password !== '123456') {
        return send(200, `<!DOCTYPE html><html><body><div id="tips">用户名或密码错误</div></body></html>`);
      }
      return send(302, '', { Location: '/jwglxt/xtgl/index_initMenu.html', 'Set-Cookie': 'JSESSIONID=demo; Path=/' });
    });
    return;
  }

  if (url.pathname === '/jwglxt/xtgl/index_initMenu.html') {
    if (!logged) return send(200, '<html><body>用户登录</body></html>');
    return send(200, JSON.stringify([
      { name: '学生课表查询', url: '/jwglxt/xskb/xskb_list.do?gnmkdm=N253506', gnmkdm: 'N253506' },
      { name: '校历', url: '/jwglxt/xlcx/xlcx_cxXl.html', gnmkdm: 'N2151' },
      { xm: '张三', xh: '20230001' },
    ]), { 'Content-Type': 'application/json; charset=utf-8' });
  }

  if (url.pathname === '/jwglxt/xtgl/index.html') {
    return send(200, '<html><body><span id="xm">张三</span><span id="xh">20230001</span></body></html>');
  }

  if (url.pathname === '/jwglxt/xskb/xskb_list.do') {
    if (!logged) return send(302, '', { Location: '/jwglxt/xtgl/login_slogin.html' });
    return send(200, scheduleHtml);
  }

  if (url.pathname === '/jwglxt/xlcx/xlcx_cxXl.html') {
    if (!logged) return send(302, '', { Location: '/jwglxt/xtgl/login_slogin.html' });
    return send(200, calendarHtml());
  }

  send(404, 'not found');
});

server.listen(3200, '127.0.0.1', () => console.log('mock jwxt on http://127.0.0.1:3200'));
