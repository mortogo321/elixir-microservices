import { createApp } from "./app";

const app = createApp({
  apiUrl: process.env.API_URL || "http://localhost:4000/api",
}).listen(Number(process.env.PORT || 3000));

console.log(
  `🦊 Bun server is running at ${app.server?.hostname}:${app.server?.port}`,
);
console.log(
  `📚 Swagger docs available at http://localhost:${app.server?.port}/swagger`,
);

// As the main process of a container, Bun ignores SIGTERM unless it is handled.
// A hot reload runs this file again, so the previous handler is replaced.
process.removeAllListeners("SIGTERM").on("SIGTERM", async () => {
  await app.stop();
  process.exit(0);
});

export type App = typeof app;
