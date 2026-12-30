# express-icf-shim

[express](https://expressjs.com) 4.x and 5.x ICF shim, `if_http_extension`

The ABAP code must set correct status and content types in responses.

`npm install express --save-dev`, or `npm install express@4 --save-dev`

## Usage

```js
import express from 'express';
import {initializeABAP} from "../output/init.mjs";
import {cl_express_icf_shim} from "../output/cl_express_icf_shim.clas.mjs";
await initializeABAP();

...

app.use(express.raw({type: "*/*"}));

...

// express 5
app.all("/abap{*splat}", async function (req, res) {
  await cl_express_icf_shim.run({req, res, class: "ZCL_HTTP_HANDLER"});
});

// express 4
app.all(["/abap", "/abap*"], async function (req, res) {
  await cl_express_icf_shim.run({req, res, class: "ZCL_HTTP_HANDLER"});
});

...
```

Express 5 does not accept the `*` wildcard of express 4, `"/abap{*splat}"` matches the same paths as `["/abap", "/abap*"]`.

## Request header fields

The headers of the request are passed to the handler, together with the pseudo header fields of the ICF that the shim sets, for example `~request_method`, `~request_uri`, `~path`, `~query_string` and `~remote_addr`.

- Names starting with `~` are reserved for the ICF: headers in `req.headers` with such a name are skipped, so neither a client nor express middleware can set them.
- `~remote_addr` is the address of the peer, `req.socket.remoteAddress`, and empty when `req` has no `socket`. Behind a reverse proxy it is the address of the proxy, `X-Forwarded-For` is not used.

## Compression

A handler that calls `server->response->set_compression( )`, or `server->set_compression( )`, gets its response compressed with gzip, if the client accepts it in `Accept-Encoding`.

- By default only text is compressed: `text/*`, JSON, JavaScript and XML, including `image/svg+xml`. With `options = 1` every content type is, with `options = 0` none.
- The shim sets `Content-Encoding` and `Vary`, and makes a strong `ETag` weak, `W/"..."`.
- The body is sent as it is when it does not get smaller, when the handler set `Content-Encoding` or `Content-Range`, or when `req` has no `acceptsEncodings`, for example in a service worker.

## ICF service tree

`CL_ICF_TREE` keeps the ICF service tree in the database tables `ICFSERVICE` (the nodes), `ICFSERVLOC` (activation), `ICFHANDLER` (the handler classes of a node) and `ICFDOCU` (descriptions), so it needs a database connection, see `test/setup.mjs`.

Every service is below the virtual host `DEFAULT_HOST`, the node with a parent GUID of zeros, which is created at first use.

## Handlers from SICF objects

Requires express 5, and `@abaplint/transpiler-cli` 2.15.0 or later, which inserts the SICF objects it transpiles into the tables of the ICF service tree.

Leave out `class`, and the shim finds the handler classes in the ICF service tree from the path of the request:

```js
app.all("/{*splat}", async function (req, res, next) {
  await cl_express_icf_shim.run({req, res, next});
});
```

The root, `/`, answers with an HTML page that lists the services that have handlers, with their handler classes and descriptions, and links to open them. An inactive service is listed without a link.

- The service is found as in SAP: by the segments of the path, case insensitive, and by alternative names.
- A node without handlers uses the handlers of the nearest node above it that has handlers.
- The handlers are called in `ICFORDER`. The next handler is only called when the previous one sets `if_http_extension~flow_rc` to `co_flow_ok_others_opt` or `co_flow_ok_others_mand`.
- `~script_name` is the path to the node with the handlers, and `~path_info` is the rest of the path. A `base` that is passed is used instead.
- When no service with a handler is found, the response is 404, or `next()` is called if `next` is passed, so other express routes can answer. An inactive service gives 403.
- The SICF objects and the ICF tables in `src/ddic` must be in the files that are transpiled, and a database connection is needed, see `test/setup.mjs`.

When `class` is passed, the shim works as before and does not read the ICF service tree.

## Stateful sessions

A handler that calls `server->set_session_stateful( stateful = if_http_server=>co_enabled )` gets a session: the shim answers with the cookie `sap-contextid`, and the following requests that send it are handled by the same handler instances, so their attributes keep the state of the requests before. `set_session_stateful( stateful = if_http_server=>co_disabled )` ends the session after the request.

- The cookie path is the `path` given to `set_session_stateful( )`, else the script name of the service, else `/`.
- The requests of one session run one after the other, a request waits until the one before it in the same session has finished.
- The sessions are kept in the memory of the Node.js process; a session that was not used for 30 minutes is dropped.
