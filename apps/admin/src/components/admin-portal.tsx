"use client";

import { useState, type FormEvent } from "react";
import { ApiError } from "@amir-chat/api-client";
import type {
  AdminOverview,
  AdminRoom,
  AdminUser,
} from "@amir-chat/api-client";
import { adminApiClient } from "../services/api-client";

interface DashboardData {
  overview: AdminOverview;
  users: AdminUser[];
  rooms: AdminRoom[];
}

function errorMessage(error: unknown): string {
  return error instanceof Error ? error.message : "The request failed.";
}

export function AdminPortal() {
  const [handle, setHandle] = useState("");
  const [password, setPassword] = useState("");
  const [token, setToken] = useState<string | null>(null);
  const [adminUserId, setAdminUserId] = useState<string | null>(null);
  const [dashboard, setDashboard] = useState<DashboardData | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  async function loadDashboard(accessToken: string, userId = adminUserId) {
    const [overview, users, rooms] = await Promise.all([
      adminApiClient.adminOverview(accessToken),
      adminApiClient.adminUsers(accessToken),
      adminApiClient.adminRooms(accessToken),
    ]);
    setDashboard({ overview, users, rooms });
    setToken(accessToken);
    setAdminUserId(userId);
  }

  async function signIn(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true);
    setError("");
    try {
      const session = await adminApiClient.login({ handle, password });
      const accessToken = session.accessToken || session.token;
      if (!accessToken) {
        throw new Error("The API did not return an access token.");
      }
      if (!session.user?.id) {
        throw new Error("The API did not return the signed-in user identity.");
      }
      await loadDashboard(accessToken, session.user.id);
      setPassword("");
    } catch (requestError) {
      setDashboard(null);
      setToken(null);
      setAdminUserId(null);
      setError(
        requestError instanceof ApiError &&
          (requestError.status === 401 || requestError.status === 403)
          ? "This account does not have an active administrator session. Sign in with an ADMIN account."
          : errorMessage(requestError),
      );
    } finally {
      setBusy(false);
    }
  }

  async function refreshDashboard() {
    if (!token) return;
    setBusy(true);
    try {
      await loadDashboard(token);
      setError("");
    } catch (requestError) {
      if (
        requestError instanceof ApiError &&
        (requestError.status === 401 || requestError.status === 403)
      ) {
        setDashboard(null);
        setToken(null);
        setAdminUserId(null);
        setError("Administrator session expired or access was revoked. Sign in again.");
      } else {
        setError(errorMessage(requestError));
      }
    } finally {
      setBusy(false);
    }
  }

  async function signOut() {
    if (token) {
      try {
        await adminApiClient.logout(token);
      } catch (requestError) {
        setError(`Signed out locally; server logout failed: ${errorMessage(requestError)}`);
      }
    }
    setToken(null);
    setAdminUserId(null);
    setDashboard(null);
    setPassword("");
  }

  async function updateUserStatus(user: AdminUser) {
    if (!token || user.id === adminUserId) return;
    const banned = !user.user.isBanned;
    const action = banned ? "ban" : "unban";
    if (
      !window.confirm(
        `Are you sure you want to ${action} ${user.displayName} (${user.handle})?`,
      )
    ) {
      return;
    }

    setBusy(true);
    setError("");
    try {
      await adminApiClient.setAdminUserBanned(token, user.id, banned);
      setDashboard((current) =>
        current
          ? {
              ...current,
              users: current.users.map((candidate) =>
                candidate.id === user.id
                  ? {
                      ...candidate,
                      user: { ...candidate.user, isBanned: banned },
                    }
                  : candidate,
              ),
            }
          : current,
      );
    } catch (requestError) {
      setError(errorMessage(requestError));
    } finally {
      setBusy(false);
    }
  }

  async function closeRoom(room: AdminRoom) {
    if (!token || !window.confirm(`Close the room "${room.title}" now?`)) {
      return;
    }

    setBusy(true);
    setError("");
    try {
      const result = await adminApiClient.closeAdminRoom(token, room.id);
      if (!result.closed) return;
      setDashboard((current) =>
        current
          ? {
              ...current,
              overview: {
                ...current.overview,
                liveRooms: Math.max(0, current.overview.liveRooms - 1),
              },
              rooms: current.rooms.map((candidate) =>
                candidate.id === room.id
                  ? { ...candidate, isLive: false }
                  : candidate,
              ),
            }
          : current,
      );
      if (!result.liveKitClosed) {
        setError("The room was closed in the API, but LiveKit could not confirm the remote close.");
      }
    } catch (requestError) {
      setError(errorMessage(requestError));
    } finally {
      setBusy(false);
    }
  }

  if (!dashboard) {
    return (
      <main className="flex min-h-screen items-center justify-center bg-neutral-950 px-5 text-neutral-100">
        <section className="w-full max-w-md rounded-2xl border border-amber-500/30 bg-neutral-900 p-8 shadow-2xl">
          <p className="text-xs font-semibold uppercase tracking-[0.3em] text-amber-400">
            AMIR CHAT
          </p>
          <h1 className="mt-3 text-3xl font-semibold">Admin sign in</h1>
          <p className="mt-2 text-sm leading-6 text-neutral-400">
            The API verifies your administrator role before returning any
            dashboard data. Sessions are held in memory only.
          </p>
          <form className="mt-7 space-y-4" onSubmit={signIn}>
            <label className="block text-sm text-neutral-300">
              Account handle
              <input
                autoComplete="username"
                className="mt-2 w-full rounded-lg border border-neutral-700 bg-neutral-950 px-3 py-3 text-white outline-none focus:border-amber-400"
                onChange={(event) => setHandle(event.target.value)}
                placeholder="@handle"
                required
                value={handle}
              />
            </label>
            <label className="block text-sm text-neutral-300">
              Password
              <input
                autoComplete="current-password"
                className="mt-2 w-full rounded-lg border border-neutral-700 bg-neutral-950 px-3 py-3 text-white outline-none focus:border-amber-400"
                onChange={(event) => setPassword(event.target.value)}
                required
                type="password"
                value={password}
              />
            </label>
            {error && (
              <p className="rounded-lg border border-red-900 bg-red-950/50 p-3 text-sm text-red-200" role="alert">
                {error}
              </p>
            )}
            <button
              className="w-full rounded-lg bg-amber-400 px-4 py-3 font-semibold text-neutral-950 transition hover:bg-amber-300 disabled:cursor-wait disabled:opacity-60"
              disabled={busy}
              type="submit"
            >
              {busy ? "Verifying access…" : "Sign in"}
            </button>
          </form>
        </section>
      </main>
    );
  }

  return (
    <main className="min-h-screen bg-neutral-950 text-neutral-100">
      <header className="border-b border-neutral-800 bg-neutral-900/80">
        <div className="mx-auto flex max-w-7xl items-center justify-between px-5 py-5">
          <div>
            <p className="text-xs font-semibold uppercase tracking-[0.3em] text-amber-400">
              AMIR CHAT
            </p>
            <h1 className="mt-1 text-xl font-semibold">Administration</h1>
          </div>
          <div className="flex items-center gap-3">
            <button
              className="rounded-lg border border-neutral-700 px-4 py-2 text-sm hover:border-amber-400 disabled:opacity-50"
              disabled={busy}
              onClick={refreshDashboard}
              type="button"
            >
              Refresh
            </button>
            <button
              className="rounded-lg bg-amber-400 px-4 py-2 text-sm font-semibold text-neutral-950 hover:bg-amber-300"
              onClick={signOut}
              type="button"
            >
              Sign out
            </button>
          </div>
        </div>
      </header>

      <div className="mx-auto max-w-7xl space-y-8 px-5 py-8">
        {error && (
          <p className="rounded-lg border border-red-900 bg-red-950/50 p-3 text-sm text-red-200" role="alert">
            {error}
          </p>
        )}
        <section aria-label="Platform statistics" className="grid gap-4 sm:grid-cols-3">
          {[
            ["Registered users", dashboard.overview.users],
            ["All rooms", dashboard.overview.rooms],
            ["Live rooms", dashboard.overview.liveRooms],
          ].map(([label, value]) => (
            <article
              className="rounded-xl border border-neutral-800 bg-neutral-900 p-5"
              key={label}
            >
              <p className="text-sm text-neutral-400">{label}</p>
              <p className="mt-3 text-3xl font-semibold text-amber-300">
                {value}
              </p>
            </article>
          ))}
        </section>

        <section className="rounded-xl border border-neutral-800 bg-neutral-900">
          <div className="border-b border-neutral-800 px-5 py-4">
            <h2 className="font-semibold">Users</h2>
            <p className="mt-1 text-xs text-neutral-500">
              Latest 100 accounts; account secrets are never returned.
            </p>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full min-w-[640px] text-left text-sm">
              <thead className="text-xs uppercase tracking-wide text-neutral-500">
                <tr>
                  <th className="px-5 py-3">Account</th>
                  <th className="px-5 py-3">Role</th>
                  <th className="px-5 py-3">Coins</th>
                  <th className="px-5 py-3">Created</th>
                  <th className="px-5 py-3">Status</th>
                  <th className="px-5 py-3">Action</th>
                </tr>
              </thead>
              <tbody>
                {dashboard.users.map((user) => (
                  <tr className="border-t border-neutral-800" key={user.id}>
                    <td className="px-5 py-3">
                      <span className="block font-medium">{user.displayName}</span>
                      <span className="text-xs text-neutral-500">{user.handle}</span>
                    </td>
                    <td className="px-5 py-3">{user.user.role}</td>
                    <td className="px-5 py-3">{user.user.coinBalance}</td>
                    <td className="px-5 py-3 text-neutral-400">
                      {new Date(user.createdAt).toLocaleDateString()}
                    </td>
                    <td className="px-5 py-3">
                      <span className={user.user.isBanned ? "text-red-300" : "text-emerald-400"}>
                        {user.user.isBanned ? "Banned" : "Active"}
                      </span>
                    </td>
                    <td className="px-5 py-3">
                      {user.id === adminUserId || user.user.role === "ADMIN" ? (
                        <span className="text-xs text-neutral-500">Protected</span>
                      ) : (
                        <button
                          className="rounded-md border border-neutral-700 px-3 py-1.5 text-xs font-medium hover:border-amber-400 disabled:opacity-50"
                          disabled={busy}
                          onClick={() => updateUserStatus(user)}
                          type="button"
                        >
                          {user.user.isBanned ? "Unban" : "Ban"}
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
                {dashboard.users.length === 0 && (
                  <tr>
                    <td className="px-5 py-6 text-neutral-400" colSpan={6}>
                      No users are available.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </section>

        <section className="rounded-xl border border-neutral-800 bg-neutral-900">
          <div className="border-b border-neutral-800 px-5 py-4">
            <h2 className="font-semibold">Rooms</h2>
            <p className="mt-1 text-xs text-neutral-500">
              Current room records from the API.
            </p>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full min-w-[640px] text-left text-sm">
              <thead className="text-xs uppercase tracking-wide text-neutral-500">
                <tr>
                  <th className="px-5 py-3">Room</th>
                  <th className="px-5 py-3">Host</th>
                  <th className="px-5 py-3">Category</th>
                  <th className="px-5 py-3">Status</th>
                  <th className="px-5 py-3">Action</th>
                </tr>
              </thead>
              <tbody>
                {dashboard.rooms.map((room) => (
                  <tr className="border-t border-neutral-800" key={room.id}>
                    <td className="px-5 py-3 font-medium">{room.title}</td>
                    <td className="px-5 py-3 text-neutral-300">
                      {room.host.displayName} <span className="text-neutral-500">{room.host.handle}</span>
                    </td>
                    <td className="px-5 py-3">{room.category}</td>
                    <td className="px-5 py-3">
                      <span className={room.isLive ? "text-emerald-400" : "text-neutral-500"}>
                        {room.isLive ? "Live" : "Offline"}
                      </span>
                    </td>
                    <td className="px-5 py-3">
                      {room.isLive ? (
                        <button
                          className="rounded-md border border-red-900 px-3 py-1.5 text-xs font-medium text-red-200 hover:border-red-500 disabled:opacity-50"
                          disabled={busy}
                          onClick={() => closeRoom(room)}
                          type="button"
                        >
                          Close room
                        </button>
                      ) : (
                        <span className="text-xs text-neutral-500">Closed</span>
                      )}
                    </td>
                  </tr>
                ))}
                {dashboard.rooms.length === 0 && (
                  <tr>
                    <td className="px-5 py-6 text-neutral-400" colSpan={5}>
                      No rooms are available.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </section>
      </div>
    </main>
  );
}
