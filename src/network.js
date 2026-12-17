// WebSocket client for multiplayer presence (rooms handled by server/server.mjs).
export class Net {
  constructor(url) {
    this.url = url;
    this.ws = null;
    this.selfId = null;
    this.players = [];
    this.connected = false;
    this.handlers = new Map();
    this._closedByUs = false;
    this._retry = 0;
  }

  on(type, fn) {
    if (!this.handlers.has(type)) this.handlers.set(type, new Set());
    this.handlers.get(type).add(fn);
  }

  emit(type, payload) {
    const set = this.handlers.get(type);
    if (set) for (const fn of set) fn(payload);
  }

  connect() {
    if (this.ws && (this.ws.readyState === WebSocket.OPEN || this.ws.readyState === WebSocket.CONNECTING)) return;
    try {
      this.ws = new WebSocket(this.url);
    } catch (err) {
      console.warn('[net] websocket create failed', err);
      this.scheduleReconnect();
      return;
    }
    this.ws.onopen = () => {
      this.connected = true;
      this._retry = 0;
      this.emit('open');
    };
    this.ws.onmessage = (ev) => {
      let msg;
      try { msg = JSON.parse(ev.data); } catch { return; }
      if (!msg || typeof msg !== 'object') return;
      if (msg.t === 'welcome') {
        this.selfId = msg.id;
        this.players = Array.isArray(msg.players) ? msg.players : [];
        this.emit('update', this.players);
      } else if (msg.t === 'roster') {
        this.players = Array.isArray(msg.players) ? msg.players : [];
        this.emit('update', this.players);
      } else if (msg.t === 'join') {
        this.emit('join', msg.player);
      } else if (msg.t === 'leave') {
        this.emit('leave', msg.id);
      }
    };
    this.ws.onclose = () => {
      this.connected = false;
      this.players = [];
      this.emit('update', this.players);
      this.emit('close');
      if (!this._closedByUs) this.scheduleReconnect();
    };
    this.ws.onerror = () => {
      try { this.ws.close(); } catch { /* ignore */ }
    };
  }

  scheduleReconnect() {
    this._retry = Math.min(5, this._retry + 1);
    clearTimeout(this._timer);
    this._timer = setTimeout(() => this.connect(), 1200 * this._retry);
  }

  send(msg) {
    if (!this.ws || this.ws.readyState !== WebSocket.OPEN) return;
    try { this.ws.send(JSON.stringify(msg)); } catch { /* ignore */ }
  }

  close() {
    this._closedByUs = true;
    clearTimeout(this._timer);
    try { this.ws?.close(); } catch { /* ignore */ }
  }
}
