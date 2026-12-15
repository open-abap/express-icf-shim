import express from 'express';
import {initializeABAP} from "../output/init.mjs";
import {cl_express_icf_shim} from "../output/project/cl_express_icf_shim.clas.mjs";

await initializeABAP();

export function startServer(quiet) {
  const PORT = 3030;

  const app = express();
  app.disable('x-powered-by');
  app.set('etag', false);
  app.use(express.raw({type: "*/*"}));

// ------------------

// a RegExp path works with both express 4 and 5
  app.all(/^\/ztestabap/, async function (req, res) {
    await cl_express_icf_shim.run({
      req,
      res,
      class: "ZCL_HTTP_HANDLER",
      base: new abap.types.String().set("/ztestabap")
    });
  });

  app.all(/^\/zsession/, async function (req, res) {
    await cl_express_icf_shim.run({
      req,
      res,
      class: "ZCL_HTTP_SESSION",
      base: new abap.types.String().set("/zsession")
    });
  });

// ------------------

// handlers from the ICF service tree

// the lookup includes the mount path of app.use()
  app.use("/sap", async function (req, res) {
    await cl_express_icf_shim.run({req, res});
  });

// with next, a path not found in the ICF service tree goes to the next route
  app.all(/^\/zfall/, async function (req, res, next) {
    await cl_express_icf_shim.run({req, res, next});
  });

  app.all(/^\/zfall/, function (req, res) {
    res.send("fallthrough");
  });

// everything else, the root lists the services
  app.all(/.*/, async function (req, res) {
    await cl_express_icf_shim.run({req, res});
  });

// ------------------

  const server = app.listen(PORT);
  if (quiet !== true) {
    console.log("Listening on port http://localhost:" + PORT + "/");
  }

  return server;
}