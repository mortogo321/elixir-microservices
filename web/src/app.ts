import { cors } from "@elysiajs/cors";
import { openapi } from "@elysiajs/openapi";
import { Elysia } from "elysia";
import { createProxy, type ProxyOptions } from "./lib/api-client";
import { apiRoutes } from "./routes/api";
import { authUiRoutes } from "./routes/auth-ui";
import { healthRoutes } from "./routes/health";

export function createApp(options: ProxyOptions) {
  return new Elysia()
    .use(
      cors({
        origin: ["http://localhost:4000", "http://localhost:3000"],
        methods: ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allowedHeaders: ["Content-Type", "Authorization"],
      }),
    )
    .use(
      openapi({
        path: "/swagger",
        provider: "swagger-ui",
        // The default is whatever release the CDN calls the latest
        swagger: { version: "5.36.0" },
        exclude: { paths: ["/", /^\/auth\//] },
        documentation: {
          info: {
            title: "Elixir Bun Microservice API",
            version: "1.0.0",
            description:
              "API Gateway for Elixir Phoenix backend with real-time support",
          },
          tags: [
            { name: "health", description: "Health check endpoints" },
            { name: "auth", description: "Authentication endpoints" },
            { name: "users", description: "User management endpoints" },
            { name: "messages", description: "Message endpoints" },
          ],
          components: {
            securitySchemes: { bearer: { type: "http", scheme: "bearer" } },
          },
        },
      }),
    )
    .get("/", ({ redirect }) => redirect("/auth/login"))
    .use(healthRoutes)
    .use(apiRoutes(createProxy(options)))
    .use(authUiRoutes);
}
