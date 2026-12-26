#!/bin/bash
root=$1; port=$2; shift 2
mkdir -p "$root"/{home,agent,data,demo}
if [ ! -e "$root/agent/models.json" ]; then
cat > "$root/agent/models.json" <<EOF
{"providers":{"stub":{"name":"Stub","baseUrl":"http://127.0.0.1:$port/v1","api":"openai-completions","apiKey":"none","models":[{"id":"stub-1","input":["text","image"]},{"id":"stub-2","input":["text","image"]}]},"anthropic":{"name":"Anthropic","baseUrl":"http://127.0.0.1:$port/v1","api":"openai-completions","apiKey":"none","models":[{"id":"claude-haiku-5-5","input":["text","image"],"reasoning":true,"contextWindow":200000,"maxTokens":32000,"cost":{"input":1,"output":5,"cacheRead":0.1,"cacheWrite":1.25}}]}}}
EOF
echo '{}' > "$root/agent/auth.json"
echo "{\"defaultProvider\":\"${PROVIDER:-stub}\",\"defaultModel\":\"${MODEL:-stub-1}\",\"defaultThinkingLevel\":\"${THINKING:-off}\"}" > "$root/agent/settings.json"
chmod 600 "$root"/agent/*.json
fi
[ -d "$root/demo/.git" ] || { git -C "$root/demo" init -q -b main; git -C "$root/demo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m start; }
export HOME=$root/home LOCAL_STUDIO_DATA_DIR=$root/data EUKHE_CODING_AGENT_DIR=$root/agent EUKHE_DAEMON_SOCKET=$root/d.sock PYTHONDONTWRITEBYTECODE=1
exec "$@"
