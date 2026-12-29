use axum::{
    extract::{
        ws::{Message, WebSocket, WebSocketUpgrade},
        State,
    },
    http::StatusCode,
    response::IntoResponse,
    routing::get,
    Router,
};
use futures_util::{SinkExt, StreamExt};
use rand::Rng;
use serde::{Deserialize, Serialize};
use std::{
    collections::HashMap,
    net::SocketAddr,
    sync::Arc,
    time::{Duration, Instant},
};
use tokio::sync::{mpsc, RwLock};

pub const PROTO_VERSION: u32 = 1;
pub const MAX_ROOMS: usize = 200;
pub const MAX_PACKET_BYTES: usize = 65_536;
pub const DEAD_ROOM_TTL: Duration = Duration::from_secs(60);
const CODE_ALPHABET: &[u8] = b"ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PeerSummary {
    pub peer_id: i32,
    pub platform: String,
    pub player_name: String,
}

#[derive(Clone)]
struct PeerHandle {
    tx: mpsc::UnboundedSender<Message>,
    platform: String,
    player_name: String,
}

struct Room {
    max_players: usize,
    next_peer_id: i32,
    last_activity: Instant,
    peers: HashMap<i32, PeerHandle>,
}

#[derive(Clone, Default)]
pub struct RelayState {
    rooms: Arc<RwLock<HashMap<String, Room>>>,
}

#[derive(Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
enum ClientMsg {
    Create {
        #[serde(default = "default_max_players")]
        max_players: usize,
        #[serde(default = "default_platform")]
        platform: String,
        #[serde(default)]
        proto_version: u32,
        #[serde(default)]
        player_name: String,
    },
    Join {
        code: String,
        #[serde(default = "default_platform")]
        platform: String,
        #[serde(default)]
        proto_version: u32,
        #[serde(default)]
        player_name: String,
    },
    Ping,
    Leave,
}

fn default_max_players() -> usize {
    4
}

fn default_platform() -> String {
    "pc".to_string()
}

fn sanitize_platform(raw: &str) -> String {
    match raw.trim().to_ascii_lowercase().as_str() {
        "android" => "android".to_string(),
        "ios" => "ios".to_string(),
        _ => "pc".to_string(),
    }
}

fn sanitize_name(raw: &str) -> String {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        "CONTRACTOR".to_string()
    } else {
        trimmed.chars().take(16).collect()
    }
}

fn normalize_code(raw: &str) -> Option<String> {
    let clean: String = raw.trim().to_ascii_uppercase();
    if clean.len() < 4 || clean.len() > 6 {
        return None;
    }
    if !clean.bytes().all(|b| b.is_ascii_alphanumeric()) {
        return None;
    }
    Some(clean)
}

fn generate_code(existing: &HashMap<String, Room>) -> String {
    let mut rng = rand::thread_rng();
    for _ in 0..64 {
        let code: String = (0..4)
            .map(|_| {
                let idx = rng.gen_range(0..CODE_ALPHABET.len());
                CODE_ALPHABET[idx] as char
            })
            .collect();
        if !existing.contains_key(&code) {
            return code;
        }
    }
    let code: String = (0..6)
        .map(|_| {
            let idx = rng.gen_range(0..CODE_ALPHABET.len());
            CODE_ALPHABET[idx] as char
        })
        .collect();
    code
}

fn send_json(tx: &mpsc::UnboundedSender<Message>, val: serde_json::Value) {
    if let Ok(text) = serde_json::to_string(&val) {
        let _ = tx.send(Message::Text(text.into()));
    }
}

pub fn build_app(state: RelayState) -> Router {
    Router::new()
        .route("/health", get(health_handler))
        .route("/ws", get(ws_handler))
        .with_state(state)
}

pub fn spawn_sweeper(state: RelayState) {
    tokio::spawn(async move {
        let mut interval = tokio::time::interval(Duration::from_secs(15));
        loop {
            interval.tick().await;
            let now = Instant::now();
            let mut rooms = state.rooms.write().await;
            rooms.retain(|_, room| {
                !room.peers.is_empty() && now.duration_since(room.last_activity) <= DEAD_ROOM_TTL
            });
        }
    });
}

async fn health_handler() -> impl IntoResponse {
    (StatusCode::OK, "ok")
}

async fn ws_handler(
    ws: WebSocketUpgrade,
    State(state): State<RelayState>,
) -> impl IntoResponse {
    ws.max_message_size(MAX_PACKET_BYTES + 1024)
        .max_frame_size(MAX_PACKET_BYTES + 1024)
        .on_upgrade(move |socket| handle_socket(socket, state))
}

async fn handle_socket(socket: WebSocket, state: RelayState) {
    let (mut ws_sender, mut ws_receiver) = socket.split();
    let (tx, mut rx) = mpsc::unbounded_channel::<Message>();

    let writer_task = tokio::spawn(async move {
        while let Some(msg) = rx.recv().await {
            if ws_sender.send(msg).await.is_err() {
                break;
            }
        }
    });

    let mut room_code: Option<String> = None;
    let mut my_peer_id: i32 = 0;

    while let Some(Ok(msg)) = ws_receiver.next().await {
        match msg {
            Message::Text(text) => {
                let Ok(parsed) = serde_json::from_str::<ClientMsg>(&text) else {
                    send_json(
                        &tx,
                        serde_json::json!({"type": "error", "code": "INVALID_CODE"}),
                    );
                    continue;
                };
                match parsed {
                    ClientMsg::Leave => {
                        break;
                    }
                    ClientMsg::Ping => {
                        if let Some(code) = &room_code {
                            if let Some(room) = state.rooms.write().await.get_mut(code) {
                                room.last_activity = Instant::now();
                            }
                        }
                        send_json(&tx, serde_json::json!({"type": "pong"}));
                    }
                    ClientMsg::Create {
                        max_players,
                        platform,
                        proto_version,
                        player_name,
                    } => {
                        if proto_version != PROTO_VERSION {
                            send_json(
                                &tx,
                                serde_json::json!({"type": "error", "code": "VERSION_MISMATCH"}),
                            );
                            continue;
                        }
                        if room_code.is_some() {
                            continue;
                        }
                        let cap = max_players.clamp(2, 4);
                        let plat = sanitize_platform(&platform);
                        let pname = sanitize_name(&player_name);
                        let mut rooms = state.rooms.write().await;
                        if rooms.len() >= MAX_ROOMS {
                            send_json(
                                &tx,
                                serde_json::json!({"type": "error", "code": "RATE_LIMIT"}),
                            );
                            continue;
                        }
                        let code = generate_code(&rooms);
                        let mut peers = HashMap::new();
                        peers.insert(
                            1,
                            PeerHandle {
                                tx: tx.clone(),
                                platform: plat.clone(),
                                player_name: pname,
                            },
                        );
                        rooms.insert(
                            code.clone(),
                            Room {
                                max_players: cap,
                                next_peer_id: 2,
                                last_activity: Instant::now(),
                                peers,
                            },
                        );
                        room_code = Some(code.clone());
                        my_peer_id = 1;
                        send_json(
                            &tx,
                            serde_json::json!({
                                "type": "created",
                                "code": code,
                                "peer_id": 1,
                                "platform": plat,
                            }),
                        );
                    }
                    ClientMsg::Join {
                        code,
                        platform,
                        proto_version,
                        player_name,
                    } => {
                        if proto_version != PROTO_VERSION {
                            send_json(
                                &tx,
                                serde_json::json!({"type": "error", "code": "VERSION_MISMATCH"}),
                            );
                            continue;
                        }
                        if room_code.is_some() {
                            continue;
                        }
                        let Some(norm_code) = normalize_code(&code) else {
                            send_json(
                                &tx,
                                serde_json::json!({"type": "error", "code": "INVALID_CODE"}),
                            );
                            continue;
                        };
                        let plat = sanitize_platform(&platform);
                        let pname = sanitize_name(&player_name);
                        let mut rooms = state.rooms.write().await;
                        let Some(room) = rooms.get_mut(&norm_code) else {
                            send_json(
                                &tx,
                                serde_json::json!({"type": "error", "code": "ROOM_NOT_FOUND"}),
                            );
                            continue;
                        };
                        if room.peers.len() >= room.max_players {
                            send_json(
                                &tx,
                                serde_json::json!({"type": "error", "code": "ROOM_FULL"}),
                            );
                            continue;
                        }
                        let assigned_id = room.next_peer_id;
                        room.next_peer_id += 1;
                        room.last_activity = Instant::now();

                        let existing_peers: Vec<PeerSummary> = room
                            .peers
                            .iter()
                            .map(|(&pid, ph)| PeerSummary {
                                peer_id: pid,
                                platform: ph.platform.clone(),
                                player_name: ph.player_name.clone(),
                            })
                            .collect();

                        for (&_other_id, other_ph) in room.peers.iter() {
                            send_json(
                                &other_ph.tx,
                                serde_json::json!({
                                    "type": "peer_connected",
                                    "peer_id": assigned_id,
                                    "platform": plat,
                                    "player_name": pname,
                                }),
                            );
                        }

                        room.peers.insert(
                            assigned_id,
                            PeerHandle {
                                tx: tx.clone(),
                                platform: plat.clone(),
                                player_name: pname,
                            },
                        );
                        room_code = Some(norm_code.clone());
                        my_peer_id = assigned_id;
                        send_json(
                            &tx,
                            serde_json::json!({
                                "type": "joined",
                                "code": norm_code,
                                "peer_id": assigned_id,
                                "peers": existing_peers,
                            }),
                        );
                    }
                }
            }
            Message::Binary(data) => {
                if data.len() < 4 || data.len() > MAX_PACKET_BYTES {
                    if data.len() > MAX_PACKET_BYTES {
                        send_json(
                            &tx,
                            serde_json::json!({"type": "error", "code": "RATE_LIMIT"}),
                        );
                    }
                    continue;
                }
                let Some(code) = &room_code else {
                    continue;
                };
                if my_peer_id <= 0 {
                    continue;
                }
                let target = i32::from_le_bytes([data[0], data[1], data[2], data[3]]);
                let mut out_buf = Vec::with_capacity(data.len());
                out_buf.extend_from_slice(&my_peer_id.to_le_bytes());
                out_buf.extend_from_slice(&data[4..]);

                let mut rooms = state.rooms.write().await;
                if let Some(room) = rooms.get_mut(code) {
                    room.last_activity = Instant::now();
                    if target == 0 {
                        for (&pid, ph) in room.peers.iter() {
                            if pid != my_peer_id {
                                let _ = ph.tx.send(Message::Binary(out_buf.clone().into()));
                            }
                        }
                    } else if target > 0 {
                        if target != my_peer_id {
                            if let Some(ph) = room.peers.get(&target) {
                                let _ = ph.tx.send(Message::Binary(out_buf.into()));
                            }
                        }
                    } else {
                        let excluded = target.saturating_abs();
                        for (&pid, ph) in room.peers.iter() {
                            if pid != my_peer_id && pid != excluded {
                                let _ = ph.tx.send(Message::Binary(out_buf.clone().into()));
                            }
                        }
                    }
                }
            }
            Message::Ping(payload) => {
                if let Some(code) = &room_code {
                    if let Some(room) = state.rooms.write().await.get_mut(code) {
                        room.last_activity = Instant::now();
                    }
                }
                let _ = tx.send(Message::Pong(payload));
            }
            Message::Pong(_) => {
                if let Some(code) = &room_code {
                    if let Some(room) = state.rooms.write().await.get_mut(code) {
                        room.last_activity = Instant::now();
                    }
                }
            }
            Message::Close(_) => break,
        }
    }

    if let Some(code) = room_code {
        let mut rooms = state.rooms.write().await;
        if my_peer_id == 1 {
            if let Some(room) = rooms.remove(&code) {
                for (&pid, ph) in room.peers.iter() {
                    if pid != 1 {
                        send_json(&ph.tx, serde_json::json!({"type": "host_disconnected"}));
                    }
                }
            }
        } else if let Some(room) = rooms.get_mut(&code) {
            room.peers.remove(&my_peer_id);
            room.last_activity = Instant::now();
            for (&_pid, ph) in room.peers.iter() {
                send_json(
                    &ph.tx,
                    serde_json::json!({
                        "type": "peer_disconnected",
                        "peer_id": my_peer_id,
                    }),
                );
            }
            if room.peers.is_empty() {
                rooms.remove(&code);
            }
        }
    }

    drop(tx);
    let _ = writer_task.await;
}

#[tokio::main]
async fn main() {
    let port: u16 = std::env::var("PORT")
        .ok()
        .and_then(|s| s.parse::<u16>().ok())
        .unwrap_or(8080);
    let state = RelayState::default();
    spawn_sweeper(state.clone());
    let app = build_app(state);
    let addr = SocketAddr::from(([0, 0, 0, 0], port));
    println!("AISLE ZERO Relay listening on http://{addr}");
    let listener = tokio::net::TcpListener::bind(addr).await.unwrap();
    axum::serve(listener, app).await.unwrap();
}

#[cfg(test)]
mod tests {
    use super::*;
    use tokio_tungstenite::{connect_async, tungstenite::Message as TMsg};

    async fn spawn_test_server() -> SocketAddr {
        let state = RelayState::default();
        let app = build_app(state);
        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let addr = listener.local_addr().unwrap();
        tokio::spawn(async move {
            let _ = axum::serve(listener, app).await;
        });
        addr
    }

    async fn recv_json(
        rx: &mut futures_util::stream::SplitStream<
            tokio_tungstenite::WebSocketStream<
                tokio_tungstenite::MaybeTlsStream<tokio::net::TcpStream>,
            >,
        >,
    ) -> serde_json::Value {
        while let Some(Ok(msg)) = rx.next().await {
            if let TMsg::Text(t) = msg {
                return serde_json::from_str(&t).unwrap();
            }
        }
        panic!("expected json message");
    }

    async fn recv_bin(
        rx: &mut futures_util::stream::SplitStream<
            tokio_tungstenite::WebSocketStream<
                tokio_tungstenite::MaybeTlsStream<tokio::net::TcpStream>,
            >,
        >,
    ) -> Vec<u8> {
        while let Some(Ok(msg)) = rx.next().await {
            if let TMsg::Binary(b) = msg {
                return b.to_vec();
            }
        }
        panic!("expected binary message");
    }

    fn mk_bin(target: i32, payload: &[u8]) -> TMsg {
        let mut v = Vec::with_capacity(4 + payload.len());
        v.extend_from_slice(&target.to_le_bytes());
        v.extend_from_slice(payload);
        TMsg::Binary(v.into())
    }

    #[tokio::test]
    async fn crossplay_create_join_routing_and_host_disconnect() {
        let addr = spawn_test_server().await;
        let url = format!("ws://{addr}/ws");

        let (ws1, _) = connect_async(&url).await.unwrap();
        let (mut tx1, mut rx1) = ws1.split();
        tx1.send(TMsg::Text(
            serde_json::json!({"type":"create","max_players":2,"platform":"pc","proto_version":1,"player_name":"PC_HOST"})
                .to_string()
                .into(),
        ))
        .await
        .unwrap();
        let created = recv_json(&mut rx1).await;
        assert_eq!(created["type"], "created");
        assert_eq!(created["peer_id"], 1);
        assert_eq!(created["platform"], "pc");
        let code = created["code"].as_str().unwrap().to_string();
        assert_eq!(code.len(), 4);

        // Wrong proto_version -> VERSION_MISMATCH
        let (ws_bad, _) = connect_async(&url).await.unwrap();
        let (mut tx_bad, mut rx_bad) = ws_bad.split();
        tx_bad
            .send(TMsg::Text(
                serde_json::json!({"type":"join","code":code,"platform":"ios","proto_version":99,"player_name":"BAD"})
                    .to_string()
                    .into(),
            ))
            .await
            .unwrap();
        let bad_err = recv_json(&mut rx_bad).await;
        assert_eq!(bad_err["code"], "VERSION_MISMATCH");

        // Missing room -> ROOM_NOT_FOUND
        tx_bad
            .send(TMsg::Text(
                serde_json::json!({"type":"join","code":"ZZZZ","platform":"ios","proto_version":1,"player_name":"BAD"})
                    .to_string()
                    .into(),
            ))
            .await
            .unwrap();
        assert_eq!(recv_json(&mut rx_bad).await["code"], "ROOM_NOT_FOUND");

        // Android client joins PC host
        let (ws2, _) = connect_async(&url).await.unwrap();
        let (mut tx2, mut rx2) = ws2.split();
        tx2.send(TMsg::Text(
            serde_json::json!({"type":"join","code":code,"platform":"android","proto_version":1,"player_name":"PHONE"})
                .to_string()
                .into(),
        ))
        .await
        .unwrap();
        let joined = recv_json(&mut rx2).await;
        assert_eq!(joined["type"], "joined");
        assert_eq!(joined["peer_id"], 2);
        assert_eq!(joined["peers"][0]["platform"], "pc");
        let pc_notified = recv_json(&mut rx1).await;
        assert_eq!(pc_notified["type"], "peer_connected");
        assert_eq!(pc_notified["platform"], "android");

        // Room full check (max_players=2)
        tx_bad
            .send(TMsg::Text(
                serde_json::json!({"type":"join","code":code,"platform":"ios","proto_version":1,"player_name":"EXTRA"})
                    .to_string()
                    .into(),
            ))
            .await
            .unwrap();
        assert_eq!(recv_json(&mut rx_bad).await["code"], "ROOM_FULL");

        // Binary direct target=2 and broadcast target=0
        tx1.send(mk_bin(2, b"hello_phone")).await.unwrap();
        let b2 = recv_bin(&mut rx2).await;
        assert_eq!(i32::from_le_bytes([b2[0], b2[1], b2[2], b2[3]]), 1);
        assert_eq!(&b2[4..], b"hello_phone");

        tx2.send(mk_bin(0, b"hello_host")).await.unwrap();
        let b1 = recv_bin(&mut rx1).await;
        assert_eq!(i32::from_le_bytes([b1[0], b1[1], b1[2], b1[3]]), 2);
        assert_eq!(&b1[4..], b"hello_host");

        // Host disconnect -> client receives host_disconnected
        drop(tx1);
        drop(rx1);
        let disc = tokio::time::timeout(Duration::from_secs(2), recv_json(&mut rx2))
            .await
            .expect("host_disconnected must arrive after dropping host socket");
        assert_eq!(disc["type"], "host_disconnected");
    }

    #[tokio::test]
    async fn android_host_pc_join_and_exclude_routing() {
        let addr = spawn_test_server().await;
        let url = format!("ws://{addr}/ws");

        let (ws1, _) = connect_async(&url).await.unwrap();
        let (mut tx1, mut rx1) = ws1.split();
        tx1.send(TMsg::Text(
            serde_json::json!({"type":"create","max_players":4,"platform":"android","proto_version":1,"player_name":"AND_HOST"})
                .to_string()
                .into(),
        ))
        .await
        .unwrap();
        let code = recv_json(&mut rx1).await["code"].as_str().unwrap().to_string();

        let (ws2, _) = connect_async(&url).await.unwrap();
        let (mut tx2, mut rx2) = ws2.split();
        tx2.send(TMsg::Text(
            serde_json::json!({"type":"join","code":code,"platform":"pc","proto_version":1,"player_name":"PC_CLIENT"})
                .to_string()
                .into(),
        ))
        .await
        .unwrap();
        assert_eq!(recv_json(&mut rx2).await["peer_id"], 2);
        let _ = recv_json(&mut rx1).await;

        let (ws3, _) = connect_async(&url).await.unwrap();
        let (mut tx3, mut rx3) = ws3.split();
        tx3.send(TMsg::Text(
            serde_json::json!({"type":"join","code":code,"platform":"ios","proto_version":1,"player_name":"IOS_CLIENT"})
                .to_string()
                .into(),
        ))
        .await
        .unwrap();
        assert_eq!(recv_json(&mut rx3).await["peer_id"], 3);
        let _ = recv_json(&mut rx1).await;
        let _ = recv_json(&mut rx2).await;

        // target = -2 -> everyone except sender (1) and peer 2 -> only peer 3 receives
        tx1.send(mk_bin(-2, b"only_ios")).await.unwrap();
        let b3 = recv_bin(&mut rx3).await;
        assert_eq!(i32::from_le_bytes([b3[0], b3[1], b3[2], b3[3]]), 1);
        assert_eq!(&b3[4..], b"only_ios");

        tx2.send(TMsg::Text(serde_json::json!({"type":"ping"}).to_string().into()))
            .await
            .unwrap();
        assert_eq!(recv_json(&mut rx2).await["type"], "pong");
    }

    #[tokio::test]
    async fn leave_triggers_immediate_host_disconnect() {
        let addr = spawn_test_server().await;
        let url = format!("ws://{addr}/ws");

        let (ws1, _) = connect_async(&url).await.unwrap();
        let (mut tx1, mut rx1) = ws1.split();
        tx1.send(TMsg::Text(
            serde_json::json!({"type":"create","max_players":4,"platform":"pc","proto_version":1,"player_name":"HOST_LV"})
                .to_string()
                .into(),
        ))
        .await
        .unwrap();
        let code = recv_json(&mut rx1).await["code"].as_str().unwrap().to_string();

        let (ws2, _) = connect_async(&url).await.unwrap();
        let (mut tx2, mut rx2) = ws2.split();
        tx2.send(TMsg::Text(
            serde_json::json!({"type":"join","code":code,"platform":"android","proto_version":1,"player_name":"CLI_LV"})
                .to_string()
                .into(),
        ))
        .await
        .unwrap();
        assert_eq!(recv_json(&mut rx2).await["peer_id"], 2);
        let _ = recv_json(&mut rx1).await;

        tx1.send(TMsg::Text(serde_json::json!({"type":"leave"}).to_string().into()))
            .await
            .unwrap();
        let disc = tokio::time::timeout(Duration::from_secs(2), recv_json(&mut rx2))
            .await
            .expect("host_disconnected must arrive promptly after leave");
        assert_eq!(disc["type"], "host_disconnected");
        drop(tx2);
    }
}
