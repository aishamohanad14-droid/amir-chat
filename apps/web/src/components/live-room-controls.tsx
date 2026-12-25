"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { Room, RoomEvent } from "livekit-client";
import { io, type Socket } from "socket.io-client";

interface LiveRoomControlsProps {
  roomId: string;
  token: string;
  userId: string;
}

interface VoiceSeat {
  seatIndex: number;
  userId: string;
  isMuted: boolean;
  user: {
    displayName: string;
  };
}

interface VoiceTokenResponse {
  url: string;
  token: string;
  canPublish: boolean;
  isMuted: boolean;
}

const apiBaseUrl = (
  process.env.NEXT_PUBLIC_API_URL ?? "http://localhost:3001"
).replace(/\/+$/, "");

export function LiveRoomControls({
  roomId,
  token,
  userId,
}: LiveRoomControlsProps) {
  const liveKitRoom = useRef<Room | null>(null);
  const [seats, setSeats] = useState<VoiceSeat[]>([]);
  const [muted, setMuted] = useState(false);
  const [connected, setConnected] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  const request = useCallback(
    async <T,>(path: string, method = "GET", body?: unknown): Promise<T> => {
      const response = await fetch(`${apiBaseUrl}${path}`, {
        method,
        cache: "no-store",
        headers: {
          Authorization: `Bearer ${token}`,
          ...(body === undefined ? {} : { "Content-Type": "application/json" }),
        },
        ...(body === undefined ? {} : { body: JSON.stringify(body) }),
      });
      if (!response.ok) {
        throw new Error(`Request failed (${response.status})`);
      }
      return (await response.json()) as T;
    },
    [token],
  );

  const connectVoice = useCallback(async () => {
    await liveKitRoom.current?.disconnect();
    liveKitRoom.current = null;
    setConnected(false);
    const grant = await request<VoiceTokenResponse>(
      `/api/rooms/${encodeURIComponent(roomId)}/voice-token`,
      "POST",
    );
    const nextRoom = new Room();
    try {
      await nextRoom.connect(grant.url, grant.token);
      if (grant.canPublish) {
        await nextRoom.localParticipant.setMicrophoneEnabled(true);
      }
    } catch (connectionError) {
      await nextRoom.disconnect();
      throw connectionError;
    }

    nextRoom.on(RoomEvent.Disconnected, () => {
      if (liveKitRoom.current === nextRoom) {
        liveKitRoom.current = null;
        setConnected(false);
      }
    });
    liveKitRoom.current = nextRoom;
    setMuted(grant.isMuted);
    setConnected(true);
    setError("");
  }, [request, roomId]);

  const loadSeats = useCallback(async () => {
    const result = await request<VoiceSeat[]>(
      `/api/rooms/${encodeURIComponent(roomId)}/seats`,
    );
    setSeats(result);
  }, [request, roomId]);

  useEffect(() => {
    let active = true;
    const socket: Socket = io(`${apiBaseUrl}/rooms`, {
      transports: ["websocket"],
      auth: { token },
    });
    const refreshSeats = (updated: VoiceSeat[]) => {
      if (active && Array.isArray(updated)) setSeats(updated);
    };
    socket.on("connect", () => socket.emit("joinRoom", { roomId }));
    socket.on("seatsUpdated", refreshSeats);
    void loadSeats().catch((loadError: unknown) => {
      if (active) setError(loadError instanceof Error ? loadError.message : "Could not load seats.");
    });

    return () => {
      active = false;
      socket.emit("leaveRoom", { roomId });
      socket.disconnect();
      void liveKitRoom.current?.disconnect();
      liveKitRoom.current = null;
    };
  }, [loadSeats, roomId, token]);

  async function runAction(action: () => Promise<void>) {
    setBusy(true);
    setError("");
    try {
      await action();
    } catch (actionError) {
      setError(
        actionError instanceof Error ? actionError.message : "Voice action failed.",
      );
    } finally {
      setBusy(false);
    }
  }

  async function takeSeat() {
    const room = await request<{ seatCount: number }>(
      `/api/rooms/${encodeURIComponent(roomId)}`,
    );
    const currentSeats = await request<VoiceSeat[]>(
      `/api/rooms/${encodeURIComponent(roomId)}/seats`,
    );
    setSeats(currentSeats);
    const occupied = new Set(currentSeats.map((seat) => seat.seatIndex));
    const nextSeat = Array.from({ length: room.seatCount }, (_, index) => index)
      .find((index) => !occupied.has(index));
    if (nextSeat === undefined) throw new Error("No voice seats are available.");
    await request(
      `/api/rooms/${encodeURIComponent(roomId)}/seats/${nextSeat}/join`,
      "POST",
    );
    await connectVoice();
    await loadSeats();
  }

  async function toggleMute() {
    const nextMuted = !muted;
    await request(
      `/api/rooms/${encodeURIComponent(roomId)}/seats/mute`,
      "PATCH",
      { muted: nextMuted },
    );
    await connectVoice();
    await loadSeats();
  }

  async function leaveSeat() {
    await request(
      `/api/rooms/${encodeURIComponent(roomId)}/seats/leave`,
      "DELETE",
    );
    await connectVoice();
    await loadSeats();
  }

  const ownSeat = seats.find((seat) => seat.userId === userId);

  return (
    <div className="mt-5 rounded-lg border border-neutral-800 bg-neutral-950 p-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <p className="text-sm font-semibold">Live voice</p>
          <p className="mt-1 text-xs text-neutral-400">
            {connected
              ? "Connected to LiveKit"
              : "Audio is disconnected until you join"}
            {ownSeat ? ` · Seat ${ownSeat.seatIndex + 1}` : " · Listening only"}
          </p>
        </div>
        <div className="flex flex-wrap gap-2">
          {!ownSeat && !connected ? (
            <button
              className="rounded-lg bg-amber-400 px-3 py-2 text-sm font-semibold text-neutral-950 disabled:opacity-50"
              disabled={busy}
              onClick={() => void runAction(connectVoice)}
              type="button"
            >
              Listen
            </button>
          ) : !ownSeat ? (
            <button
              className="rounded-lg bg-amber-400 px-3 py-2 text-sm font-semibold text-neutral-950 disabled:opacity-50"
              disabled={busy}
              onClick={() => void runAction(takeSeat)}
              type="button"
            >
              Take a seat
            </button>
          ) : (
            <>
              {!connected && (
                <button
                  className="rounded-lg bg-amber-400 px-3 py-2 text-sm font-semibold text-neutral-950 disabled:opacity-50"
                  disabled={busy}
                  onClick={() => void runAction(connectVoice)}
                  type="button"
                >
                  Reconnect voice
                </button>
              )}
              <button
                className="rounded-lg border border-neutral-700 px-3 py-2 text-sm disabled:opacity-50"
                disabled={busy}
                onClick={() => void runAction(toggleMute)}
                type="button"
              >
                {muted ? "Unmute" : "Mute"}
              </button>
              <button
                className="rounded-lg border border-neutral-700 px-3 py-2 text-sm disabled:opacity-50"
                disabled={busy}
                onClick={() => void runAction(leaveSeat)}
                type="button"
              >
                Leave seat
              </button>
            </>
          )}
        </div>
      </div>

      <ul className="mt-4 grid grid-cols-2 gap-2 sm:grid-cols-3">
        {seats.map((seat) => (
          <li
            className="rounded-md border border-neutral-800 px-3 py-2 text-xs text-neutral-300"
            key={seat.seatIndex}
          >
            Seat {seat.seatIndex + 1}: {seat.user.displayName}
            {seat.isMuted ? " · muted" : ""}
          </li>
        ))}
      </ul>
      {error && (
        <p className="mt-3 text-sm text-red-300" role="alert">
          {error}
        </p>
      )}
      <p className="mt-3 text-xs text-neutral-500">
        Microphone publishing is granted by the API only while your seat is
        occupied and unmuted.
      </p>
    </div>
  );
}
