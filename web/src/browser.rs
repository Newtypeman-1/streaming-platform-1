//! 브라우저 기능 호출: 확인 창, JS 코드에 넣을 값.

/// 브라우저 확인 창. 취소하거나 창을 띄울 수 없으면 false.
pub fn confirm(message: &str) -> bool {
    web_sys::window().and_then(|w| w.confirm_with_message(message).ok()).unwrap_or(false)
}

/// `document::eval` 코드에 넣을 JS 값(JSON 리터럴)
pub fn js<T: serde::Serialize + ?Sized>(value: &T) -> String {
    serde_json::to_string(value).expect("JSON 직렬화는 실패하지 않는다")
}
