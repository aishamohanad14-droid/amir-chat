"use client";

import { useEffect, useState, type FormEvent } from "react";
import {
  ApiError,
  type ApiUser,
  type RoomSummary,
} from "@amir-chat/api-client";
import { webApiClient } from "../services/api-client";
import { LiveRoomControls } from "./live-room-controls";

interface WebSession {
  accessToken: string;
  user: ApiUser;
}

function messageFrom(error: unknown): string {
  if (error instanceof ApiError && error.validationErrors.length > 0) {
    return [
      error.message,
      ...error.validationErrors.map(
        ({ field, message }) => `${field}: ${message}`,
      ),
    ].join("\n");
  }
  return error instanceof Error ? error.message : "The request failed.";
}

export function WebPortal() {
  const [health, setHealth] = useState<string>("checking");
  const [apiError, setApiError] = useState("");
  const [session, setSession] = useState<WebSession | null>(null);
  const [rooms, setRooms] = useState<RoomSummary[]>([]);
  const [handle, setHandle] = useState("");
  const [displayName, setDisplayName] = useState("");
  const [password, setPassword] = useState("");
  const [mode, setMode] = useState<"login" | "register">("login");
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    let active = true;
    webApiClient
      .getHealth()
      .then((result) => {
        if (active) setHealth(result.status);
      })
      .catch((error: unknown) => {
        if (!active) return;
        setHealth("unavailable");
        setApiError(messageFrom(error));
      });
    return () => {
      active = false;
    };
  }, []);

  async function submitAuth(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true);
    setApiError("");
    try {
      const auth =
        mode === "login"
          ? await webApiClient.login({ handle, password })
          : await webApiClient.register({ handle, displayName, password });
      const accessToken = auth.accessToken || auth.token;
      if (!accessToken) {
        throw new Error("The API did not return an access token.");
      }
      const liveRooms = await webApiClient.rooms(accessToken);
      setSession({ accessToken, user: auth.user });
      setRooms(liveRooms);
      setPassword("");
    } catch (error) {
      setSession(null);
      setRooms([]);
      setApiError(messageFrom(error));
    } finally {
      setBusy(false);
    }
  }

  async function loadRooms() {
    if (!session) return;
    setBusy(true);
    setApiError("");
    try {
      setRooms(await webApiClient.rooms(session.accessToken));
    } catch (error) {
      if (error instanceof ApiError && error.status === 401) {
        setSession(null);
        setRooms([]);
        setApiError("Your session expired. Sign in again.");
      } else {
        setApiError(messageFrom(error));
      }
    } finally {
      setBusy(false);
    }
  }

  async function signOut() {
    if (session) {
      try {
        await webApiClient.logout(session.accessToken);
      } catch (error) {
        setApiError(
          `Signed out locally; server logout failed: ${messageFrom(error)}`,
        );
      }
    }
    setSession(null);
    setRooms([]);
    setPassword("");
  }

  return (
    <main className="min-h-screen bg-neutral-950 text-neutral-100">
      <header className="border-b border-neutral-800 bg-neutral-900/80">
        <div className="mx-auto flex max-w-6xl items-center justify-between px-5 py-5">
          <div>
            <p className="text-xs font-semibold uppercase tracking-[0.3em] text-amber-400">
              AMIR CHAT
            </p>
            <h1 className="mt-1 text-xl font-semibold">Discover live rooms</h1>
          </div>
          <div className="flex items-center gap-2 text-sm">
            <span
              aria-label={`API status ${health}`}
              className={`h-2.5 w-2.5 rounded-full ${health === "ok" ? "bg-emerald-400" : health === "checking" ? "bg-amber-400" : "bg-red-400"}`}
            />
            <span className="text-neutral-300">
              API {health === "checking" ? "checking" : health}
            </span>
          </div>
        </div>
      </header>

      <div className="mx-auto grid max-w-6xl gap-8 px-5 py-10 lg:grid-cols-[minmax(0,1fr)_360px]">
        <section>
          <div className="mb-5 flex items-end justify-between gap-4">
            <div>
              <p className="text-sm text-neutral-400">
                Live room listings are loaded from the authenticated API.
              </p>
              <h2 className="mt-1 text-2xl font-semibold">Live now</h2>
            </div>
            {session && (
              <button
                className="rounded-lg border border-neutral-700 px-4 py-2 text-sm hover:border-amber-400 disabled:opacity-50"
                disabled={busy}
                onClick={loadRooms}
                type="button"
              >
                Refresh
              </button>
            )}
          </div>

          {session ? (
            <div className="space-y-3">
              {rooms.map((room) => (
                <article
                  className="rounded-xl border border-neutral-800 bg-neutral-900 p-5"
                  key={room.id}
                >
                  <div className="flex items-start justify-between gap-4">
                    <div>
                      <p className="text-xs uppercase tracking-wider text-amber-400">
                        {room.category}
                      </p>
                      <h3 className="mt-2 text-lg font-semibold">
                        {room.title}
                      </h3>
                      <p className="mt-1 text-sm text-neutral-400">
                        Hosted by {room.host.displayName} · {room.host.handle}
                      </p>
                      {room.description && (
                        <p className="mt-3 text-sm leading-6 text-neutral-300">
                          {room.description}
                        </p>
                      )}
                      <LiveRoomControls
                        roomId={room.id}
                        token={session.accessToken}
                        userId={session.user.id}
                      />
                    </div>
                    <span className="shrink-0 rounded-full border border-emerald-800 px-3 py-1 text-xs text-emerald-300">
                      Live
                    </span>
                  </div>
                </article>
              ))}
              {rooms.length === 0 && (
                <div className="rounded-xl border border-dashed border-neutral-700 p-8 text-center text-sm text-neutral-400">
                  There are no live rooms in the API right now.
                </div>
              )}
            </div>
          ) : (
            <div className="rounded-xl border border-neutral-800 bg-neutral-900 p-8 text-neutral-400">
              Sign in to load current live rooms. No sample room data is shown.
            </div>
          )}
        </section>

        <aside className="h-fit rounded-xl border border-neutral-800 bg-neutral-900 p-6">
          {session ? (
            <>
              <p className="text-xs font-semibold uppercase tracking-[0.2em] text-amber-400">
                Signed in
              </p>
              <h2 className="mt-3 text-xl font-semibold">
                {session.user.displayName}
              </h2>
              <p className="mt-1 text-sm text-neutral-400">
                {session.user.handle}
              </p>
              <button
                className="mt-6 w-full rounded-lg border border-neutral-700 px-4 py-3 text-sm hover:border-amber-400"
                onClick={signOut}
                type="button"
              >
                Sign out
              </button>
            </>
          ) : (
            <>
              <div className="flex gap-2 border-b border-neutral-800 pb-4">
                <button
                  aria-pressed={mode === "login"}
                  className={`rounded-lg px-3 py-2 text-sm ${mode === "login" ? "bg-amber-400 font-semibold text-neutral-950" : "text-neutral-400 hover:text-white"}`}
                  onClick={() => setMode("login")}
                  type="button"
                >
                  Sign in
                </button>
                <button
                  aria-pressed={mode === "register"}
                  className={`rounded-lg px-3 py-2 text-sm ${mode === "register" ? "bg-amber-400 font-semibold text-neutral-950" : "text-neutral-400 hover:text-white"}`}
                  onClick={() => setMode("register")}
                  type="button"
                >
                  Create account
                </button>
              </div>
              <form className="mt-5 space-y-4" onSubmit={submitAuth}>
                <label className="block text-sm text-neutral-300">
                  Account handle
                  <input
                    aria-describedby="handle-help"
                    autoComplete="username"
                    className="mt-2 w-full rounded-lg border border-neutral-700 bg-neutral-950 px-3 py-3 text-white outline-none focus:border-amber-400"
                    onChange={(event) => setHandle(event.target.value)}
                    placeholder="@handle"
                    required
                    value={handle}
                  />
                  <span
                    className="mt-1 block text-xs leading-5 text-neutral-500"
                    id="handle-help"
                  >
                    Use 2-30 letters, numbers, underscores, periods, or hyphens.
                    The @ prefix is optional.
                  </span>
                </label>
                {mode === "register" && (
                  <label className="block text-sm text-neutral-300">
                    Display name
                    <input
                      aria-describedby="display-name-help"
                      autoComplete="name"
                      className="mt-2 w-full rounded-lg border border-neutral-700 bg-neutral-950 px-3 py-3 text-white outline-none focus:border-amber-400"
                      onChange={(event) => setDisplayName(event.target.value)}
                      minLength={2}
                      maxLength={60}
                      required
                      value={displayName}
                    />
                    <span
                      className="mt-1 block text-xs leading-5 text-neutral-500"
                      id="display-name-help"
                    >
                      Enter 2-60 characters.
                    </span>
                  </label>
                )}
                <label className="block text-sm text-neutral-300">
                  Password
                  <input
                    aria-describedby="password-help"
                    autoComplete={
                      mode === "login" ? "current-password" : "new-password"
                    }
                    className="mt-2 w-full rounded-lg border border-neutral-700 bg-neutral-950 px-3 py-3 text-white outline-none focus:border-amber-400"
                    onChange={(event) => setPassword(event.target.value)}
                    minLength={8}
                    maxLength={256}
                    required
                    type="password"
                    value={password}
                  />
                  <span
                    className="mt-1 block text-xs leading-5 text-neutral-500"
                    id="password-help"
                  >
                    Use 8-256 characters; no uppercase, number, or symbol
                    requirement.
                  </span>
                </label>
                {apiError && (
                  <p
                    className="whitespace-pre-line rounded-lg border border-red-900 bg-red-950/50 p-3 text-sm text-red-200"
                    role="alert"
                  >
                    {apiError}
                  </p>
                )}
                <button
                  className="w-full rounded-lg bg-amber-400 px-4 py-3 font-semibold text-neutral-950 hover:bg-amber-300 disabled:cursor-wait disabled:opacity-60"
                  disabled={busy}
                  type="submit"
                >
                  {busy
                    ? "Connecting…"
                    : mode === "login"
                      ? "Sign in"
                      : "Create account"}
                </button>
              </form>
            </>
          )}
          <p className="mt-5 text-xs leading-5 text-neutral-500">
            Access tokens remain in memory and are cleared when this page is
            reloaded. Use HTTPS when deploying outside local development.
          </p>
        </aside>
      </div>

      {apiError && session && (
        <div className="mx-auto max-w-6xl px-5 pb-8">
          <p
            className="rounded-lg border border-red-900 bg-red-950/50 p-3 text-sm text-red-200"
            role="alert"
          >
            {apiError}
          </p>
        </div>
      )}
    </main>
  );
}
