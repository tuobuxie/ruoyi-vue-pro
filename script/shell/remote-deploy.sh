#!/bin/bash
set -e

# ==================== 配置区域 ====================
# 远程服务器配置
REMOTE_HOST=""           # 远程服务器 IP 或域名，例如: 192.168.1.100
REMOTE_USER=""           # SSH 用户名，例如: root
REMOTE_PORT=22           # SSH 端口，默认 22
SSH_KEY=""               # SSH 私钥路径（可选），例如: ~/.ssh/id_rsa

# 本地文件路径
LOCAL_JAR_PATH="yudao-server/target/yudao-server.jar"  # 本地 jar 包路径（相对于项目根目录）
LOCAL_DEPLOY_SCRIPT="script/shell/deploy.sh"            # 本地 deploy.sh 脚本路径

# 远程服务器路径（与 deploy.sh 中的配置保持一致）
REMOTE_BASE_PATH="/work/projects/yudao-server"          # 远程服务器基础路径
REMOTE_BUILD_PATH="$REMOTE_BASE_PATH/build"             # 远程服务器 build 目录
REMOTE_DEPLOY_SCRIPT="$REMOTE_BASE_PATH/deploy.sh"      # 远程服务器 deploy.sh 路径

# ==================== 函数定义 ====================

# 检查配置
function check_config() {
    if [ -z "$REMOTE_HOST" ]; then
        echo "[错误] 请配置 REMOTE_HOST"
        exit 1
    fi
    
    if [ -z "$REMOTE_USER" ]; then
        echo "[错误] 请配置 REMOTE_USER"
        exit 1
    fi
    
    # 检查本地 jar 包是否存在
    if [ ! -f "$LOCAL_JAR_PATH" ]; then
        echo "[错误] 本地 jar 包不存在: $LOCAL_JAR_PATH"
        echo "[提示] 请先执行 mvn clean package 构建 jar 包"
        exit 1
    fi
    
    # 检查本地 deploy.sh 是否存在
    if [ ! -f "$LOCAL_DEPLOY_SCRIPT" ]; then
        echo "[错误] 本地 deploy.sh 不存在: $LOCAL_DEPLOY_SCRIPT"
        exit 1
    fi
    
    echo "[检查] 配置检查通过"
}

# 构建 SSH 命令前缀
function build_ssh_cmd() {
    SSH_CMD="ssh"
    
    if [ -n "$SSH_KEY" ]; then
        SSH_CMD="$SSH_CMD -i $SSH_KEY"
    fi
    
    SSH_CMD="$SSH_CMD -p $REMOTE_PORT"
    SSH_CMD="$SSH_CMD -o StrictHostKeyChecking=no"
    SSH_CMD="$SSH_CMD -o UserKnownHostsFile=/dev/null"
    
    echo "$SSH_CMD"
}

# 构建 SCP 命令前缀
function build_scp_cmd() {
    SCP_CMD="scp"
    
    if [ -n "$SSH_KEY" ]; then
        SCP_CMD="$SCP_CMD -i $SSH_KEY"
    fi
    
    SCP_CMD="$SCP_CMD -P $REMOTE_PORT"
    SCP_CMD="$SCP_CMD -o StrictHostKeyChecking=no"
    SCP_CMD="$SCP_CMD -o UserKnownHostsFile=/dev/null"
    
    echo "$SCP_CMD"
}

# 测试 SSH 连接
function test_connection() {
    echo "[连接] 测试 SSH 连接到 $REMOTE_USER@$REMOTE_HOST:$REMOTE_PORT ..."
    
    SSH_CMD=$(build_ssh_cmd)
    if $SSH_CMD $REMOTE_USER@$REMOTE_HOST "echo '连接成功'" > /dev/null 2>&1; then
        echo "[连接] SSH 连接测试成功"
    else
        echo "[错误] SSH 连接失败，请检查配置"
        exit 1
    fi
}

# 准备远程目录
function prepare_remote_dirs() {
    echo "[准备] 准备远程服务器目录结构..."
    
    SSH_CMD=$(build_ssh_cmd)
    $SSH_CMD $REMOTE_USER@$REMOTE_HOST << EOF
        # 创建必要的目录
        mkdir -p $REMOTE_BASE_PATH/build
        mkdir -p $REMOTE_BASE_PATH/backup
        mkdir -p $REMOTE_BASE_PATH/heapError
        
        # 确保目录权限正确
        chmod 755 $REMOTE_BASE_PATH
        chmod 755 $REMOTE_BASE_PATH/build
        chmod 755 $REMOTE_BASE_PATH/backup
        chmod 755 $REMOTE_BASE_PATH/heapError
        
        echo "[准备] 远程目录准备完成"
EOF
    
    echo "[准备] 远程目录准备完成"
}

# 上传 deploy.sh 脚本
function upload_deploy_script() {
    echo "[上传] 上传 deploy.sh 脚本到远程服务器..."
    
    SCP_CMD=$(build_scp_cmd)
    $SCP_CMD $LOCAL_DEPLOY_SCRIPT $REMOTE_USER@$REMOTE_HOST:$REMOTE_DEPLOY_SCRIPT
    
    # 设置执行权限
    SSH_CMD=$(build_ssh_cmd)
    $SSH_CMD $REMOTE_USER@$REMOTE_HOST "chmod +x $REMOTE_DEPLOY_SCRIPT"
    
    echo "[上传] deploy.sh 脚本上传完成"
}

# 上传 jar 包
function upload_jar() {
    echo "[上传] 上传 jar 包到远程服务器..."
    
    SCP_CMD=$(build_scp_cmd)
    $SCP_CMD $LOCAL_JAR_PATH $REMOTE_USER@$REMOTE_HOST:$REMOTE_BUILD_PATH/yudao-server.jar
    
    echo "[上传] jar 包上传完成"
}

# 执行远程部署
function remote_deploy() {
    echo "[部署] 开始在远程服务器执行部署..."
    
    SSH_CMD=$(build_ssh_cmd)
    $SSH_CMD $REMOTE_USER@$REMOTE_HOST "cd $REMOTE_BASE_PATH && bash $REMOTE_DEPLOY_SCRIPT"
    
    echo "[部署] 远程部署执行完成"
}

# 主函数
function main() {
    echo "=========================================="
    echo "    远程部署脚本开始执行"
    echo "=========================================="
    echo "[配置] 远程服务器: $REMOTE_USER@$REMOTE_HOST:$REMOTE_PORT"
    echo "[配置] 本地 jar 包: $LOCAL_JAR_PATH"
    echo "[配置] 远程路径: $REMOTE_BASE_PATH"
    echo "=========================================="
    
    # 检查配置
    check_config
    
    # 测试连接
    test_connection
    
    # 准备远程目录
    prepare_remote_dirs
    
    # 上传 deploy.sh
    upload_deploy_script
    
    # 上传 jar 包
    upload_jar
    
    # 执行部署
    remote_deploy
    
    echo "=========================================="
    echo "    远程部署脚本执行完成"
    echo "=========================================="
}

# 执行主函数
main

