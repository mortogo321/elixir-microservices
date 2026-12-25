import { afterAll, beforeEach, describe, expect, it } from "bun:test";
import { serve, sleep } from "bun";
import { createApp } from "./app";

interface Call {
  method: string;
  path: string;
  authorization: string | null;
  body: unknown;
}

const calls: Call[] = [];
let reply: () => Response | Promise<Response> = () => Response.json({});

const api = serve({
  port: 0,
  async fetch(request) {
    const text = await request.text();
    calls.push({
      method: request.method,
      path: new URL(request.url).pathname,
      authorization: request.headers.get("authorization"),
      body: text ? JSON.parse(text) : undefined,
    });
    return reply();
  },
});
const apiUrl = `http://localhost:${api.port}/api`;
const app = createApp({ apiUrl });

afterAll(() => api.stop(true));
beforeEach(() => {
  calls.length = 0;
  reply = () => Response.json({});
});

function send(
  method: string,
  path: string,
  { body, token }: { body?: unknown; token?: string } = {},
  target = app,
) {
  const headers = new Headers();
  if (body !== undefined) headers.set("content-type", "application/json");
  if (token) headers.set("authorization", token);
  return target.handle(
    new Request(`http://localhost${path}`, {
      method,
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
    }),
  );
}

const credentials = { email: "a@example.com", password: "secret123" };

describe("proxy", () => {
  it.each([200, 201, 401, 403, 404, 422])(
    "passes through status %i with its body",
    async (status) => {
      reply = () => Response.json({ marker: status }, { status });

      const response = await send("GET", "/api/users/me");

      expect(response.status).toBe(status);
      expect(response.headers.get("content-type")).toContain(
        "application/json",
      );
      expect(await response.json()).toEqual({ marker: status });
    },
  );

  it("passes through a non-JSON content type", async () => {
    reply = () =>
      new Response("<h1>Bad</h1>", {
        status: 500,
        headers: { "content-type": "text/html" },
      });

    const response = await send("GET", "/api/messages");

    expect(response.status).toBe(500);
    expect(response.headers.get("content-type")).toBe("text/html");
    expect(await response.text()).toBe("<h1>Bad</h1>");
  });

  it("returns an empty 204 on delete", async () => {
    reply = () => new Response(null, { status: 204 });

    const response = await send("DELETE", "/api/messages/7", {
      token: "Bearer t",
    });

    expect(response.status).toBe(204);
    expect(await response.text()).toBe("");
    expect(calls).toEqual([
      {
        method: "DELETE",
        path: "/api/messages/7",
        authorization: "Bearer t",
        body: undefined,
      },
    ]);
  });

  it.each([
    "/api/auth/validate",
    "/api/users/me",
    "/api/users",
    "/api/users/1",
    "/api/messages/1",
  ])("forwards Authorization on %s only when sent", async (path) => {
    await send("GET", path, { token: "Bearer abc" });
    await send("GET", path);

    expect(calls.map((call) => call.authorization)).toEqual([
      "Bearer abc",
      null,
    ]);
    expect(calls[0]?.path).toBe(path);
  });

  it("wraps the register body as user", async () => {
    await send("POST", "/api/auth/register", { body: credentials });

    expect(calls[0]?.path).toBe("/api/auth/register");
    expect(calls[0]?.body).toEqual({ user: credentials });
  });

  it.each([
    ["/api/auth/login", credentials],
    ["/api/auth/refresh", { refresh_token: "r" }],
  ])("sends the body of %s as is", async (path, body) => {
    await send("POST", path, { body });

    expect(calls[0]?.path).toBe(path);
    expect(calls[0]?.body).toEqual(body);
  });

  it.each([
    ["POST", "/api/messages"],
    ["PUT", "/api/messages/3"],
  ])("wraps the body of %s %s as message", async (method, path) => {
    await send(method, path, { body: { content: "hi" }, token: "Bearer t" });

    expect(calls).toEqual([
      {
        method,
        path,
        authorization: "Bearer t",
        body: { message: { content: "hi" } },
      },
    ]);
  });
});

describe("validation", () => {
  it.each([
    ["POST", "/api/auth/register", { email: "nope", password: "secret123" }],
    ["POST", "/api/auth/register", { email: "a@example.com", password: "1" }],
    ["POST", "/api/auth/login", { email: "a@example.com" }],
    ["POST", "/api/auth/refresh", {}],
    ["POST", "/api/messages", { content: "" }],
    ["PUT", "/api/messages/1", { content: "x".repeat(1001) }],
  ])("rejects an invalid body on %s %s", async (method, path, body) => {
    const response = await send(method, path, { body });

    expect(response.status).toBe(422);
    expect(calls).toHaveLength(0);
  });

  const badIds = ["abc", "0", "-1", "1.5", "..%2Fusers", "1%2F..%2F..%2Fusers"];

  it.each(badIds)("never calls the API for the id %s", async (id) => {
    const responses = [
      await send("GET", `/api/users/${id}`),
      await send("GET", `/api/messages/${id}`),
      await send("PUT", `/api/messages/${id}`, { body: { content: "hi" } }),
      await send("DELETE", `/api/messages/${id}`),
    ];

    for (const response of responses) {
      expect([404, 422]).toContain(response.status);
    }
    expect(calls).toHaveLength(0);
  });
});

describe("API failures", () => {
  it("answers 503 when the API is down", async () => {
    const dead = serve({ port: 0, fetch: () => new Response() });
    const url = `http://localhost:${dead.port}/api`;
    await dead.stop(true);

    const response = await send(
      "GET",
      "/api/messages",
      {},
      createApp({ apiUrl: url }),
    );

    expect(response.status).toBe(503);
    expect(await response.json()).toEqual({ error: "API is unavailable" });
  });

  it("answers 504 when the API is too slow", async () => {
    reply = async () => {
      await sleep(300);
      return Response.json({});
    };

    const response = await send(
      "GET",
      "/api/messages",
      {},
      createApp({ apiUrl, timeoutMs: 50 }),
    );

    expect(response.status).toBe(504);
    expect(await response.json()).toEqual({ error: "API timed out" });
  });
});

describe("gateway routes", () => {
  it("reports health", async () => {
    const response = await send("GET", "/health");

    expect(response.status).toBe(200);
    expect(await response.json()).toMatchObject({
      status: "ok",
      service: "bun-gateway",
    });
  });

  it("redirects / to the login page", async () => {
    const response = await send("GET", "/");

    expect(response.status).toBe(302);
    expect(response.headers.get("location")).toBe("/auth/login");
  });

  it.each(["login", "register", "profile"])(
    "serves the %s page as HTML",
    async (page) => {
      const response = await send("GET", `/auth/${page}`);

      expect(response.status).toBe(200);
      expect(response.headers.get("content-type")).toContain("text/html");
      expect(await response.text()).toContain("<!DOCTYPE html>");
    },
  );

  it("documents the API without the HTML pages", async () => {
    const { paths } = await (await send("GET", "/swagger/json")).json();

    expect(Object.keys(paths).sort()).toEqual([
      "/api/auth/login",
      "/api/auth/refresh",
      "/api/auth/register",
      "/api/auth/validate",
      "/api/messages",
      "/api/messages/{id}",
      "/api/users",
      "/api/users/me",
      "/api/users/{id}",
      "/health",
    ]);
    expect(paths["/api/messages"].get.security).toBeUndefined();
    expect(paths["/api/messages"].post.security).toEqual([{ bearer: [] }]);
    expect(Object.keys(paths["/api/messages"].post.responses)).toEqual([
      "201",
      "401",
      "422",
      "503",
      "504",
    ]);
  });
});
