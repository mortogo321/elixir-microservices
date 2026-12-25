import { Elysia, t } from "elysia";
import type { ApiProxy } from "../lib/api-client";

// Ids are interpolated into the upstream path, so only positive integers pass.
const idParams = t.Object({
  id: t.String({ pattern: "^[1-9][0-9]*$" }),
});

const security = [{ bearer: [] }];

const descriptions = {
  200: "Success",
  201: "Created",
  204: "Deleted",
  401: "Wrong credentials, or a missing or invalid token",
  403: "Not the author",
  404: "Not found",
  422: "Invalid request",
  503: "The API or the auth service is unavailable",
  504: "The API timed out",
};

// Swagger UI shows the answer to a request only if its responses are documented
const responsesOf = (...statuses: (keyof typeof descriptions)[]) =>
  Object.fromEntries(
    statuses
      .concat(503, 504)
      .map((status) => [status, { description: descriptions[status] }]),
  );

export const apiRoutes = (proxy: ApiProxy) =>
  new Elysia({ prefix: "/api" })
    // Auth routes
    .post(
      "/auth/register",
      async ({ body }) => {
        return proxy({
          method: "POST",
          path: "/auth/register",
          body: { user: body },
        });
      },
      {
        body: t.Object({
          email: t.String({ format: "email" }),
          password: t.String({ minLength: 6 }),
          name: t.Optional(t.String()),
        }),
        detail: {
          tags: ["auth"],
          summary: "Register a new user",
          description: "Create a new user account and return auth token",
          responses: responsesOf(201, 422),
        },
      },
    )
    .post(
      "/auth/login",
      async ({ body }) => {
        return proxy({ method: "POST", path: "/auth/login", body: body });
      },
      {
        body: t.Object({
          email: t.String({ format: "email" }),
          password: t.String(),
        }),
        detail: {
          tags: ["auth"],
          summary: "Login",
          description: "Authenticate user and return auth token",
          responses: responsesOf(200, 401, 422),
        },
      },
    )
    .post(
      "/auth/refresh",
      async ({ body }) => {
        return proxy({ method: "POST", path: "/auth/refresh", body: body });
      },
      {
        body: t.Object({
          refresh_token: t.String(),
        }),
        detail: {
          tags: ["auth"],
          summary: "Refresh token",
          description: "Get new access token using refresh token",
          responses: responsesOf(200, 401, 422),
        },
      },
    )
    .get(
      "/auth/validate",
      async ({ headers }) => {
        return proxy({
          method: "GET",
          path: "/auth/validate",
          authorization: headers.authorization,
        });
      },
      {
        detail: {
          security,
          tags: ["auth"],
          summary: "Validate token",
          description: "Validate the current access token",
          responses: responsesOf(200, 401),
        },
      },
    )

    // User routes
    .get(
      "/users/me",
      async ({ headers }) => {
        return proxy({
          method: "GET",
          path: "/users/me",
          authorization: headers.authorization,
        });
      },
      {
        detail: {
          security,
          tags: ["users"],
          summary: "Get current user",
          description: "Returns the currently authenticated user",
          responses: responsesOf(200, 401),
        },
      },
    )
    .get(
      "/users",
      async ({ headers }) => {
        return proxy({
          method: "GET",
          path: "/users",
          authorization: headers.authorization,
        });
      },
      {
        detail: {
          security,
          tags: ["users"],
          summary: "List all users",
          description: "Returns a list of all users",
          responses: responsesOf(200, 401),
        },
      },
    )
    .get(
      "/users/:id",
      async ({ params, headers }) => {
        return proxy({
          method: "GET",
          path: `/users/${params.id}`,
          authorization: headers.authorization,
        });
      },
      {
        params: idParams,
        detail: {
          security,
          tags: ["users"],
          summary: "Get user by ID",
          description: "Returns a specific user by their ID",
          responses: responsesOf(200, 401, 404, 422),
        },
      },
    )

    // Message routes
    .get(
      "/messages",
      async () => {
        return proxy({ method: "GET", path: "/messages" });
      },
      {
        detail: {
          tags: ["messages"],
          summary: "List messages",
          description: "Returns a list of all messages (public)",
          responses: responsesOf(200),
        },
      },
    )
    .post(
      "/messages",
      async ({ body, headers }) => {
        return proxy({
          method: "POST",
          path: "/messages",
          body: { message: body },
          authorization: headers.authorization,
        });
      },
      {
        body: t.Object({
          content: t.String({ minLength: 1, maxLength: 1000 }),
        }),
        detail: {
          security,
          tags: ["messages"],
          summary: "Create message",
          description: "Create a new message (requires authentication)",
          responses: responsesOf(201, 401, 422),
        },
      },
    )
    .get(
      "/messages/:id",
      async ({ params, headers }) => {
        return proxy({
          method: "GET",
          path: `/messages/${params.id}`,
          authorization: headers.authorization,
        });
      },
      {
        params: idParams,
        detail: {
          security,
          tags: ["messages"],
          summary: "Get message by ID",
          description: "Returns a specific message by its ID",
          responses: responsesOf(200, 401, 404, 422),
        },
      },
    )
    .put(
      "/messages/:id",
      async ({ params, body, headers }) => {
        return proxy({
          method: "PUT",
          path: `/messages/${params.id}`,
          body: { message: body },
          authorization: headers.authorization,
        });
      },
      {
        params: idParams,
        body: t.Object({
          content: t.String({ minLength: 1, maxLength: 1000 }),
        }),
        detail: {
          security,
          tags: ["messages"],
          summary: "Update message",
          description: "Update an existing message (owner only)",
          responses: responsesOf(200, 401, 403, 404, 422),
        },
      },
    )
    .delete(
      "/messages/:id",
      async ({ params, headers }) => {
        return proxy({
          method: "DELETE",
          path: `/messages/${params.id}`,
          authorization: headers.authorization,
        });
      },
      {
        params: idParams,
        detail: {
          security,
          tags: ["messages"],
          summary: "Delete message",
          description: "Delete a message (owner only)",
          responses: responsesOf(204, 401, 403, 404, 422),
        },
      },
    );
