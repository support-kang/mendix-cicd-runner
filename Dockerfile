# DinD 방식의 빌드를 위한 빌드용 이미지, 이 위에서 멘딕스 앱을 빌드하고 레지스트리에 푸시한다.

# 기반은 가벼운 Alpine 리눅스 (Docker 공식 이미지 사용)
FROM docker:24.0.5

# 1. 시스템 기본 패키지 설치 (젠킨스 파일 + 파이썬 스크립트 구동용)
# - python3, py3-pip: 파이썬 스크립트 실행용
# - git: 소스 코드 관리용
# - curl, bash: 기본 유틸리티
# - sqlite: 파이썬 스크립트에서 .mpr 파일 버전 확인할 때 sqlite3 모듈이 필요함
# - tzdata, ca-certificates: 시간대 및 SSL 인증서 관련 필수 패키지
RUN apk add --no-cache \
    python3 \
    py3-pip \
    git \
    bash \
    curl \
    sqlite \
    make \
    tzdata \
    ca-certificates \
    openssl

# 2. 파이썬 필수 라이브러리 설치
# 빌드 스크립트(build.py, download_offline_deps.py) 실행을 위한 의존성 설치
# requests: HTTP 요청용 / setuptools, wheel: 패키지 관리용
RUN pip3 install --no-cache-dir --break-system-packages requests setuptools wheel pyyaml jinja2 backoff httplib2 distro cryptography psycopg2-binary

# 3. Docker Compose 설치 (젠킨스 파일에 있던 내용 최신화)
# Alpine 리눅스용 바이너리를 받아야 합니다.
RUN mkdir -p ~/.docker/cli-plugins/ && \
    curl -SL https://github.com/docker/compose/releases/download/v2.24.5/docker-compose-linux-x86_64 -o ~/.docker/cli-plugins/docker-compose && \
    chmod +x ~/.docker/cli-plugins/docker-compose

# 3-1. Kubectl 설치 (원격 K3s 제어용)
RUN curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl" && \
    install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl && \
    rm kubectl && \
    echo "kubectl installed successfully"

# 4. (선택사항) 환경변수 설정
ENV LANG=C.UTF-8

# 실행 시 기본적으로 쉘이 뜨도록 설정
CMD ["/bin/bash"]