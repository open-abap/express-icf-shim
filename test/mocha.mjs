import http from 'node:http';
import zlib from 'node:zlib';
import fetch from 'cross-fetch';
import {expect} from 'chai';
import {startServer} from './start.mjs';
import {cl_express_icf_shim} from "../output/project/cl_express_icf_shim.clas.mjs";

describe('Integration Test', async () => {
  let server;

  before(async () => {
    server = await startServer(true);
  });

  after(async () => {
    server.close();
  });

  describe('stateful sessions', () => {
    const get = async (path, cookie) => {
      const res = await fetch('http://localhost:3030/zsession' + path, cookie ? {headers: {cookie}} : {});
      return {text: await res.text(), setCookie: res.headers.get("set-cookie")};
    };
    const start = async () => {
      const res = await get('/start');
      expect(res.text).to.equal("1");
      expect(res.setCookie).to.match(/^sap-contextid=[0-9A-F]{32}; Path=\/zsession; HttpOnly$/);
      return res.setCookie.split(";")[0];
    };

    it('without a session, every request gets a new instance', async () => {
      expect((await get('/x')).text).to.equal("1");
      const res = await get('/x');
      expect(res.text).to.equal("1");
      expect(res.setCookie).to.equal(null);
    });

    it('set_session_stateful keeps the instance for the requests with the cookie', async () => {
      const cookie = await start();
      expect(await get('/x', cookie)).to.deep.equal({text: "2", setCookie: null});
      expect((await get('/x', "other=1; " + cookie)).text).to.equal("3");
      expect((await get('/x')).text).to.equal("1");
    });

    it('two sessions do not share the instance', async () => {
      const first = await start();
      const second = await start();
      expect(first).to.not.equal(second);
      expect((await get('/x', first)).text).to.equal("2");
      expect((await get('/x', second)).text).to.equal("2");
      expect((await get('/x', first)).text).to.equal("3");
    });

    it('set_session_stateful( co_disabled ) ends the session', async () => {
      const cookie = await start();
      const res = await get('/end', cookie);
      expect(res.text).to.equal("2");
      expect(res.setCookie).to.equal("sap-contextid=; Path=/zsession; Max-Age=0; HttpOnly");
      expect((await get('/x', cookie)).text).to.equal("1");
    });

    it('an unknown session id is a request without a session', async () => {
      expect(await get('/x', "sap-contextid=00000000000000000000000000000000")).to.deep.equal(
        {text: "1", setCookie: null});
    });

    it('the cookie sent to another service is ignored there', async () => {
      const cookie = await start();
      const res = await fetch('http://localhost:3030/ztestabap/test8', {headers: {cookie}});
      expect(await res.text()).to.equal("hello");
      expect((await get('/x', cookie)).text).to.equal("2");
    });

    it('the path of set_session_stateful is the path of the cookie', async () => {
      expect((await get('/path')).setCookie).to.match(/; Path=\/zsession\/path; HttpOnly$/);
    });

    it('the requests of one session run one after the other', async () => {
      const cookie = await start();
      const texts = (await Promise.all([get('/slow', cookie), get('/x', cookie)])).map(r => r.text);
      expect(texts).to.deep.equal(["2", "3"]);
    });
  });

  describe('handlers from SICF objects', () => {
    const get = async (path) => {
      const res = await fetch('http://localhost:3030' + path);
      return {status: res.status, text: await res.text()};
    };

    before(async () => {
      await abap.context.databaseConnections["DEFAULT"].execute(
        `UPDATE icfservloc SET icfactive = '' WHERE icf_name = 'ZINACTIVE';`);
    });

    it('the service node', async () => {
      expect(await get('/sap/bc/zgeneric')).to.deep.equal(
        {status: 200, text: "script:/sap/bc/zgeneric info:;"});
    });

    it('the rest of the path is path info', async () => {
      expect(await get('/sap/bc/zgeneric/more/stuff?x=1')).to.deep.equal(
        {status: 200, text: "script:/sap/bc/zgeneric info:/more/stuff;"});
      expect((await get('/sap/bc/zgeneric/')).text).to.equal("script:/sap/bc/zgeneric info:/;");
    });

    it('case insensitive, the script name in the case of the request', async () => {
      expect((await get('/SAP/bc/zGeneric/X')).text).to.equal("script:/SAP/bc/zGeneric info:/X;");
    });

    it('a node without handlers uses the handlers of its parent', async () => {
      expect((await get('/sap/bc/zgeneric/zchild/abc')).text).to.equal(
        "script:/sap/bc/zgeneric info:/zchild/abc;");
    });

    it('alternative name', async () => {
      expect((await get('/sap/bc/zone/x')).text).to.equal("script:/sap/bc/zone info:/x;");
    });

    it('the next handler runs when flow_rc says so', async () => {
      expect((await get('/sap/bc/zmulti')).text).to.equal("pass;script:/sap/bc/zmulti info:;");
    });

    it('the next handler does not run by default', async () => {
      expect((await get('/sap/bc/zfirst')).text).to.equal("script:/sap/bc/zfirst info:;");
    });

    it('not found, a node without handlers above it', async () => {
      expect((await get('/sap/bc/znothing')).status).to.equal(404);
      expect((await get('/sap')).status).to.equal(404);
    });

    it('inactive service', async () => {
      expect((await get('/sap/bc/zinactive')).status).to.equal(403);
    });

    it('with next, found', async () => {
      expect((await get('/zfall/zhit/x')).text).to.equal("script:/zfall/zhit info:/x;");
    });

    it('with next, not found goes to the next route', async () => {
      expect(await get('/zfall/other')).to.deep.equal({status: 200, text: "fallthrough"});
    });

    it('the root lists the services with handlers', async () => {
      const res = await fetch('http://localhost:3030/');
      expect(res.status).to.equal(200);
      expect(res.headers.get("content-type")).to.include("text/html");
      const rows = (await res.text()).split("\n").filter(l => l.startsWith("<tr><td>"));
      expect(rows).to.deep.equal([
        `<tr><td><a href="/sap/bc/zfirst/">/sap/bc/zfirst/</a></td><td>ZCL_HTTP_ECHO, ZCL_HTTP_PASS</td><td></td></tr>`,
        `<tr><td><a href="/sap/bc/zgeneric/">/sap/bc/zgeneric/</a></td><td>ZCL_HTTP_ECHO</td><td>echo &amp; &lt;test&gt;</td></tr>`,
        `<tr><td>/sap/bc/zinactive/ (inactive)</td><td>ZCL_HTTP_ECHO</td><td></td></tr>`,
        `<tr><td><a href="/sap/bc/zmulti/">/sap/bc/zmulti/</a></td><td>ZCL_HTTP_PASS, ZCL_HTTP_ECHO</td><td></td></tr>`,
        `<tr><td><a href="/zfall/zhit/">/zfall/zhit/</a></td><td>ZCL_HTTP_ECHO</td><td></td></tr>`,
      ]);
    });
  });

  describe('request header fields', () => {
    const parse = (text) => Object.fromEntries(text.trimEnd().split("\n").map(line => {
      const index = line.indexOf("=");
      return [line.substring(0, index), line.substring(index + 1)];
    }));
    const get = async (headers) => {
      const res = await fetch('http://localhost:3030/ztestabap/test10', {headers});
      expect(res.status).to.equal(200);
      return parse(await res.text());
    };
    const loopback = /^(::1|(::ffff:)?127\.0\.0\.1)$/;

    it('a client cannot change the method', async () => {
      const fields = await get({'~request_method': 'POST'});
      expect(fields["get_method"]).to.equal("GET");
      expect(fields["~request_method"]).to.equal("GET");
    });

    it('unknown pseudo header fields of a client are skipped', async () => {
      const fields = await get({'~foo': 'bar', '~Foo2': 'bar'});
      expect(fields).to.not.have.any.keys("~foo", "~foo2");
    });

    it('~remote_addr is the address of the peer', async () => {
      expect((await get({}))["~remote_addr"]).to.match(loopback);
    });

    it('a client cannot change ~remote_addr', async () => {
      const fields = await get({'~remote_addr': '192.0.2.1', 'x-forwarded-for': '192.0.2.2'});
      expect(fields["~remote_addr"]).to.match(loopback);
      expect(fields["x-forwarded-for"]).to.equal("192.0.2.2");
    });

    it('normal header fields are unchanged', async () => {
      const fields = await get({'X-Custom': 'Some ~Value=1', 'x~y': 'tilde inside'});
      expect(fields["x-custom"]).to.equal("Some ~Value=1");
      expect(fields["x~y"]).to.equal("tilde inside");
    });

    it('a request object without a socket', async () => {
      const path = "/ztestabap/test10";
      const req = {body: undefined, headers: {"x-custom": "1", "~remote_addr": "192.0.2.1"}, method: "GET", path, url: path};
      const sent = {};
      const res = {
        append: () => res,
        status: (code) => { sent.status = code; return res; },
        send: (body) => { sent.body = body.toString("utf8"); return res; },
      };
      await cl_express_icf_shim.run({req, res, class: "ZCL_HTTP_HANDLER"});
      expect(sent.status).to.equal(200);
      const fields = parse(sent.body);
      expect(fields["~remote_addr"]).to.equal("");
      expect(fields["x-custom"]).to.equal("1");
      expect(fields["get_method"]).to.equal("GET");
    });
  });

  describe('set_compression', () => {
    const plain = "hello world ".repeat(500);
// http.request, as fetch decompresses the body
    const get = (query, headers = {"accept-encoding": "gzip, deflate, br"}, method = "GET") => new Promise((resolve, reject) => {
      http.request({port: 3030, path: "/ztestabap/test11?" + query, headers, method}, (res) => {
        const chunks = [];
        res.on("data", c => chunks.push(c));
        res.on("end", () => resolve({status: res.statusCode, headers: res.headers, body: Buffer.concat(chunks)}));
      }).on("error", reject).end();
    });
    const expectGzip = (res) => {
      expect(res.headers["content-encoding"]).to.equal("gzip");
      expect(res.headers["vary"]).to.equal("Accept-Encoding");
      expect(res.headers["content-length"]).to.equal(String(res.body.length));
      expect(res.body.length).to.be.below(plain.length);
      expect(zlib.gunzipSync(res.body).toString()).to.equal(plain);
    };
    const expectPlain = (res, vary) => {
      expect(res.headers["content-encoding"]).to.equal(undefined);
      expect(res.headers["vary"]).to.equal(vary);
      expect(res.headers["etag"]).to.equal('"abc"');
      expect(res.body.toString()).to.equal(plain);
    };

    it('gzip, with a weak etag', async () => {
      const res = await get("call=default");
      expectGzip(res);
      expect(res.headers["etag"]).to.equal('W/"abc"');
      expect(res.headers["content-type"]).to.equal("text/javascript; charset=utf-8");
    });

    it('set_compression of the server', async () => {
      expectGzip(await get("call=server"));
    });

    it('not called, or called with none', async () => {
      expectPlain(await get(""), undefined);
      expectPlain(await get("call=none"), undefined);
    });

    it('the client does not accept gzip', async () => {
      for (const headers of [{}, {"accept-encoding": "br"}, {"accept-encoding": "gzip;q=0, *"}, {"accept-encoding": "identity, gzip;q=0.5"}]) {
        expectPlain(await get("call=default", headers), "Accept-Encoding");
      }
    });

    it('by mime type, or in all cases', async () => {
      expectPlain(await get("call=default&type=image/png"), undefined);
      expectGzip(await get("call=all&type=image/png"));
      expectGzip(await get("call=default&type=image/svg%2Bxml"));
      expectGzip(await get("call=default&type=application/json"));
    });

    it('a body that does not get smaller is sent as it is', async () => {
      const res = await get("call=default&small=X");
      expect(res.headers["content-encoding"]).to.equal(undefined);
      expect(res.headers["vary"]).to.equal("Accept-Encoding");
      expect(res.body.toString()).to.equal("x");
    });

    it('a body the handler encoded is not encoded again', async () => {
      const res = await get("call=default&encoding=br");
      expect(res.headers["content-encoding"]).to.equal("br");
      expect(res.body.toString()).to.equal(plain);
    });

    it('vary of the handler is kept', async () => {
      expect((await get("call=default&vary=Cookie")).headers["vary"]).to.equal("Cookie, Accept-Encoding");
      expect((await get("call=default&vary=accept-encoding")).headers["vary"]).to.equal("accept-encoding");
      expect((await get("call=default&vary=*")).headers["vary"]).to.equal("*");
    });

    it('the weak etag gives 304', async () => {
      const res = await get("call=default", {"accept-encoding": "gzip", "if-none-match": 'W/"abc"'});
      expect(res.status).to.equal(304);
      expect(res.body.length).to.equal(0);
    });

    it('HEAD has the headers of GET', async () => {
      const head = await get("call=default", undefined, "HEAD");
      const full = await get("call=default");
      expect(head.body.length).to.equal(0);
      for (const name of ["content-encoding", "content-length", "vary", "etag"]) {
        expect(head.headers[name]).to.equal(full.headers[name]);
      }
    });

    it('a request object without acceptsEncodings', async () => {
      const path = "/ztestabap/test11";
      const req = {headers: {"accept-encoding": "gzip"}, method: "GET", path, url: path + "?call=default"};
      let sent;
      const res = {append: () => res, status: () => res, send: (body) => { sent = body.toString(); return res; }};
      await cl_express_icf_shim.run({req, res, class: "ZCL_HTTP_HANDLER"});
      expect(sent).to.equal(plain);
    });
  });

  it('root unknown', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/');
    expect(res.status).to.equal(200);
    expect(await res.text()).to.equal("unknown path");
  });

  it('test1: basic 200 with text', async () => {
    const res = await fetch('http://localhost:3030/ztestabap');
    expect(res.status).to.equal(200);
    expect(await res.text()).to.equal("boo, path:/ztestabap, method:GET, request_method:GET, info:");
    expect(res.headers.get("content-type")).to.include("text/plain");
    expect(res.headers.get("content-length")).to.equal("59");
  });

  it('test2: content-type via set_header_field', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test2');
    expect(res.status).to.equal(200);
    expect(await res.text()).to.equal("<b>hello /test2<b>");
    expect(res.headers.get("content-type")).to.include("text/html")
  });

  it('test3: set cache-control header field', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test3');
    expect(res.status).to.equal(200);
    expect(res.headers.get("cache-control") || "").to.include("no-store")
  });

  it('test4: request_uri', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test4');
    expect(res.status).to.equal(200);
    expect(await res.text()).to.equal("/ztestabap/test4");
  });

  it('test4: request_uri with query', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test4?foo=bar');
    expect(res.status).to.equal(200);
    expect(await res.text()).to.equal("/ztestabap/test4?foo=bar");
  });

  it('test5: path_translated_expanded', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test5');
    expect(res.status).to.equal(200);
    expect(await res.text()).to.equal("/ztestabap/test5");
  });

  it('test6: query_string', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test6?foo=bar');
    expect(res.status).to.equal(200);
    expect(await res.text()).to.equal("foo=bar");
  });

  it('test7: form_fields', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test7?foo=bar&MOO=BOO');
    expect(res.status).to.equal(200);
    expect((await res.text()).trimEnd()).to.equal(`foo=bar
moo=BOO
foo=bar
MOO=BOO`);
  });

  it('test8: implicit content type', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test8');
    expect(res.status).to.equal(200);
    expect(res.headers.get("content-type")).to.include("text/html");
  });
  it('test9: form fields from a posted form body', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test9', {
      method: 'POST',
      headers: {'content-type': 'application/x-www-form-urlencoded'},
      body: 'name=hello+world&sign=%26%3D&caf%C3%A9=ok'});
    expect(res.status).to.equal(200);
    expect(await res.text()).to.equal(`name=hello world
sign=&=
caf\u00e9=ok
get_form_field:hello world`);
  });

  it('test9: a charset parameter on the form content type', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test9', {
      method: 'POST',
      headers: {'content-type': 'application/x-www-form-urlencoded; charset=UTF-8'},
      body: 'name=x'});
    expect(await res.text()).to.equal(`name=x
get_form_field:x`);
  });

  it('test9: body fields come before query string fields', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test9?name=query&q=1', {
      method: 'POST',
      headers: {'content-type': 'application/x-www-form-urlencoded'},
      body: 'name=body'});
    expect(await res.text()).to.equal(`name=body
name=query
q=1
get_form_field:body`);
  });

  it('test9: a body that is not a form gives no fields', async () => {
    const res = await fetch('http://localhost:3030/ztestabap/test9?q=1', {
      method: 'POST',
      headers: {'content-type': 'text/plain'},
      body: 'name=body'});
    expect(await res.text()).to.equal(`q=1
get_form_field:`);
  });
});
