import Foundation

@testable import OMLXMenubarStatus

/// Recorded oMLX admin API payloads, trimmed to relevant fields and shaped
/// after the server's `routes.py` / `server_metrics.py` responses.
enum Fixtures {
    static let statsFull = #"""
    {
      "total_tokens_served": 1234567,
      "total_cached_tokens": 512345,
      "cache_efficiency": 41.5,
      "total_prompt_tokens": 987654,
      "total_completion_tokens": 246913,
      "total_requests": 1523,
      "avg_prefill_tps": 812.5,
      "avg_generation_tps": 42.1,
      "uptime_seconds": 3661.5,
      "scheme": "http",
      "host": "127.0.0.1",
      "port": 8000,
      "api_key_set": true,
      "active_models": {
        "models": [
          {
            "id": "Qwen3-8B-4bit",
            "pinned": false,
            "is_loading": false,
            "active_requests": 1,
            "waiting_requests": 0,
            "waiting": [],
            "activities": [],
            "prefilling": [],
            "generating": [
              {
                "request_id": "g1",
                "elapsed_seconds": 12.5,
                "generated_tokens": 512,
                "tokens_per_second": 41.0,
                "last_activity_age_seconds": 0.1,
                "prompt_tokens": 256,
                "max_tokens": 4096
              }
            ],
            "idle_seconds": 0.0,
            "ttl_remaining_seconds": null
          }
        ],
        "model_memory_used": 31501724030,
        "model_memory_max": 88573582832,
        "memory_pressure": {
          "enabled": true,
          "current_bytes": 31501724030,
          "soft_bytes": 79716224548,
          "hard_bytes": 84144903690,
          "pressure_level": "ok"
        },
        "total_active_requests": 1,
        "total_waiting_requests": 0
      },
      "runtime_cache": {
        "total_size_bytes": 13314398617,
        "total_num_files": 312,
        "disk_max_bytes": 53687091200,
        "ssd_cache_unavailable": false
      },
      "engines": {
        "mlx": {"name": "mlx", "version": "0.31.1", "commit": "abc1234"},
        "mlx-lm": {"name": "mlx-lm", "version": "0.30.2", "commit": null}
      }
    }
    """#

    static let statsMinimal = #"{"total_requests": 3}"#

    static let statsWithNulls = #"""
    {"total_requests": null, "cache_efficiency": null, "active_models": null}
    """#

    /// Some oMLX versions echo the API key in the stats response. The app
    /// must not retain it.
    static let statsWithSecretEcho = #"""
    {"total_requests": 1, "api_key": "sk-secret-echo", "api_key_set": true}
    """#

    static let activityBusy = #"""
    {
      "active_models": {
        "models": [
          {
            "id": "Qwen3-8B-4bit",
            "pinned": false,
            "is_loading": false,
            "active_requests": 2,
            "waiting_requests": 1,
            "waiting": [
              {
                "request_id": "w1",
                "queue_position": 1,
                "elapsed_seconds": 2.5,
                "prompt_tokens": 128
              }
            ],
            "prefilling": [
              {
                "request_id": "p1",
                "processed": 640,
                "total": 1024,
                "speed": 900.0,
                "eta": 0.42,
                "elapsed": 0.7,
                "detail": "via M5max"
              }
            ],
            "generating": [
              {
                "request_id": "g1",
                "elapsed_seconds": 12.5,
                "generated_tokens": 512,
                "tokens_per_second": 41.0,
                "last_activity_age_seconds": 0.1,
                "prompt_tokens": 256,
                "max_tokens": 4096
              }
            ],
            "activities": [],
            "idle_seconds": 0.0,
            "ttl_remaining_seconds": null
          },
          {
            "id": "Embedder",
            "pinned": true,
            "is_loading": false,
            "active_requests": 1,
            "waiting_requests": 0,
            "waiting": [],
            "prefilling": [],
            "generating": [],
            "activities": [
              {"kind": "embed", "detail": "batch 4", "elapsed_seconds": 0.3}
            ],
            "idle_seconds": null
          }
        ],
        "model_memory_used": 31501724030,
        "model_memory_max": 88573582832,
        "memory_pressure": {
          "enabled": true,
          "current_bytes": 31501724030,
          "soft_bytes": 79716224548,
          "hard_bytes": 84144903690,
          "pressure_level": "ok"
        },
        "total_active_requests": 3,
        "total_waiting_requests": 1
      }
    }
    """#

    /// Two generating rows on one model plus one on another, for the
    /// summed live generation rate.
    static let activityBatchRates = #"""
    {
      "active_models": {
        "models": [
          {
            "id": "Qwen3-8B-4bit",
            "generating": [
              {"request_id": "g1", "tokens_per_second": 41.0},
              {"request_id": "g2", "tokens_per_second": 23.5}
            ]
          },
          {
            "id": "Embedder",
            "generating": [{"request_id": "g3", "tokens_per_second": 12.25}]
          }
        ]
      }
    }
    """#

    static let activityIdle = #"""
    {
      "active_models": {
        "models": [
          {
            "id": "Qwen3-8B-4bit",
            "active_requests": 0,
            "waiting_requests": 0,
            "waiting": [],
            "prefilling": [],
            "generating": [],
            "activities": [],
            "idle_seconds": 44455.94,
            "estimated_size_formatted": "4.7GB",
            "ttl_remaining_seconds": 240.5
          }
        ],
        "model_memory_used": 15000000000,
        "model_memory_max": 88573582832,
        "memory_pressure": {"enabled": true, "pressure_level": "ok"},
        "total_active_requests": 0,
        "total_waiting_requests": 0
      }
    }
    """#

    /// A model mid-load: sizes plus the server's load progress estimate.
    static let activityLoading = #"""
    {
      "active_models": {
        "models": [
          {
            "id": "Qwen3-8B-4bit",
            "is_loading": true,
            "loading_elapsed_seconds": 12.5,
            "loading_estimated_seconds": 40.0,
            "loading_remaining_seconds_estimate": 27.5,
            "estimated_size": 4650000000,
            "estimated_size_formatted": "4.7GB",
            "actual_size": 4650000000,
            "actual_size_formatted": "4.7GB",
            "idle_seconds": null
          }
        ]
      }
    }
    """#

    /// Real shape of `GET /admin/api/device-info`, including the
    /// `owner_hash` device identifier the app must ignore.
    static let deviceInfoFull = #"""
    {
      "chip_name": "M5",
      "chip_variant": "Max",
      "memory_gb": 64,
      "gpu_cores": 40,
      "owner_hash": "0000000000000000000000000000000000000000000000000000000000000000"
    }
    """#

    static let activityEmpty = #"{"active_models": {"models": []}}"#

    static let activityBare = #"{}"#
}

/// Decodes fixture JSON with the app's decoder configuration.
func decodeFixture<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
    try OMLXJSON.makeDecoder().decode(type, from: Data(json.utf8))
}
