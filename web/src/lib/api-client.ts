export interface ProxyOptions {
  apiUrl: string;
  timeoutMs?: number;
}

export interface ProxyRequest {
  method: "GET" | "POST" | "PUT" | "DELETE";
  path: string;
  body?: unknown;
  authorization?: string;
}

export type ApiProxy = (request: ProxyRequest) => Promise<Response>;

export function createProxy({
  apiUrl,
  timeoutMs = 5000,
}: ProxyOptions): ApiProxy {
  return async ({ method, path, body, authorization }) => {
    const headers = new Headers();
    if (body !== undefined) headers.set("Content-Type", "application/json");
    if (authorization) headers.set("Authorization", authorization);

    try {
      const upstream = await fetch(`${apiUrl}${path}`, {
        method,
        headers,
        body: body === undefined ? undefined : JSON.stringify(body),
        redirect: "manual",
        signal: AbortSignal.timeout(timeoutMs),
      });

      const contentType = upstream.headers.get("content-type");
      return new Response(
        upstream.status === 204 ? null : await upstream.arrayBuffer(),
        {
          status: upstream.status,
          headers: contentType ? { "Content-Type": contentType } : undefined,
        },
      );
    } catch (error) {
      if (error instanceof Error && error.name === "TimeoutError") {
        return Response.json({ error: "API timed out" }, { status: 504 });
      }
      return Response.json({ error: "API is unavailable" }, { status: 503 });
    }
  };
}
