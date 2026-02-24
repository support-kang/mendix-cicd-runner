# Mendix CI/CD Runner & Pipeline

[English](#english-version) | [한국어](#korean-version)

<a name="korean-version"></a>

## 📖 프로젝트 개요
이 프로젝트(**ci-runner**)는 Mendix 애플리케이션의 **CI/CD 파이프라인을 실행하는 전용 Runner 이미지**와, 이를 활용한 **GitLab CI / Jenkins 파이프라인 설정**을 제공합니다.

Mendix 프로젝트의 빌드 및 배포 로직을 이 리포지토리(이미지)에 캡슐화하여, **Mendix 프로젝트 자체는 최소한의 설정(`.gitlab-ci.yml` 또는 `Jenkinsfile`)만으로 CI/CD를 수행**할 수 있도록 하는 것이 목표입니다.

---

## 🏗️ 시스템 아키텍처 및 환경 구성 (System Architecture)

K3s/GitLab 인프라 구성 예시는 다음과 같습니다.

### 1. 인프라 구성 (Infrastructure)
*   **Server A (Main/Gateway Node)**: `<your-gitlab-ip>`
    *   **역할**: K3s Master, Ingress Gateway, **GitLab 본체**, **GitLab Runner** 호스팅
    *   **리소스**: 32GB RAM (권장 사양)
*   **Server B (Target Node)**: `<your-target-ip>`
    *   **역할**: 배포 대상 서버 (Dev/Staging Mendix App 구동)

### 2. GitLab 및 Runner 설정
*   **GitLab**: Omnibus 컨테이너(YAML 직접 배포), Local hostPath 데이터 저장.
    *   Access: `gitlab.<your-domain>.com`
    *   Registry: `gitlab.<your-domain>.com:5005`
*   **GitLab Runner**: Helm Chart 배포.
    *   **Executor**: Kubernetes
    *   **Privileged**: `true` (Docker-in-Docker 빌드 필수)
    *   **Service Account**: K8s 리소스 제어 권한 보유 (RBAC Enabled)

### 3. 빌드 전략 (Build Strategy)
*   **DinD (Docker-in-Docker)**: 보안상 DooD 대신 DinD 방식을 채택하여 격리된 환경에서 빌드.
*   **Multi-Stage Build**:
    1.  **Builder Image**: Mendix 소스를 컴파일하여 `.mda` 아티팩트 생성.
    2.  **Runtime Image**: 아티팩트만 복사하여 경량화된 최종 이미지 생성.
*   **Remote Deploy**:
    *   Server A(Runner)에서 빌드 후 Registry에 Push.
    *   Server A에서 `kubectl`을 통해 Server B(Target)로 배포 명령 전달 (Server B의 kubeconfig 활용).

---

## 🚀 사용 방법 (Tutorial)

Mendix 프로젝트에 CI/CD를 적용하기 위해 **GitLab CI** 또는 **Jenkins** 중 하나를 선택하여 구성할 수 있습니다.
**(추천) GitLab CI가 현재 인프라에 최적화되어 있습니다.**

### ✅ 옵션 1: GitLab CI (권장)

GitLab CI를 사용하려면 Mendix 프로젝트 루트에 다음 **두 가지**만 복사하면 됩니다.

#### 1단계: 설정 파일 복사
1.  이 리포지토리의 **`gitlab/.gitlab-ci.yml`** 파일을 Mendix 프로젝트의 **최상위 루트**로 복사합니다.
2.  이 리포지토리의 **`k8s/` 폴더** 전체를 Mendix 프로젝트의 **최상위 루트**로 복사합니다.

#### 2단계: 프로젝트 구조 확인
설정 후 Mendix 프로젝트 구조는 다음과 같아야 합니다.
```text
MyMendixProject/
├── .git/
├── .gitlab-ci.yml       <-- (복사됨) Runner 이미지 및 파이프라인 정의
├── k8s/                 <-- (복사됨) 배포 및 서비스 정의
│   ├── mendix-app.yaml
│   └── postgres.yaml
├── theme/
├── javasource/
└── MyMendixApp.mpr
```

#### 3단계: 파이프라인 변수 설정 (Optional)
기본적으로 `.gitlab-ci.yml`은 이 리포지토리에서 빌드된 `ci-runner` 이미지를 사용하도록 설정되어 있습니다.
만약 레지스트리 주소나 Runner 리포지토리 주소가 변경되었다면 `.gitlab-ci.yml` 상단의 변수를 수정하세요.

```yaml
variables:
  CUSTOM_REGISTRY_HOST: "gitlab.<your-domain>.com:5005"
  RUNNER_REPO_PATH: "gitlab.<your-domain>.com/<your-username>/ci-runner.git"
```

#### 4단계: 실행 (Push & Run)
GitLab에 코드를 푸시하면 파이프라인이 자동으로 실행됩니다.
1.  **Build Base Images**: `ci-runner` 리포지토리를 참조하여 필요한 빌드팩 이미지를 준비합니다 (캐시 활용).
2.  **Build Mendix App**: Mendix 소스를 빌드하여 Docker 이미지를 생성하고 레지스트리에 푸시합니다.
3.  **Deploy**: `k8s/mendix-app.yaml`을 사용하여 Kubernetes 클러스터(Server B)에 배포합니다.

---

### ⚠️ 옵션 2: Jenkins (대안)

> **주의**: Jenkins 파이프라인은 아직 완벽히 작동하지 않을 수 있습니다.

Jenkins를 사용하려면 `Jenkinsfile`을 사용합니다.

#### 1단계: 설정 파일 복사
1.  이 리포지토리의 **`jenkins/Jenkinsfile`** 파일을 Mendix 프로젝트 루트로 복사합니다.
2.  **`k8s/` 폴더**도 복사합니다 (배포 시 사용).

#### 2단계: Jenkins Job 설정
1.  Jenkins에서 **New Pipeline Job**을 생성합니다.
2.  **Definition**: `Pipeline script from SCM` 선택.
3.  **SCM**: Git 선택 후 Mendix 프로젝트 리포지토리 주소 입력.
4.  **Script Path**: `Jenkinsfile`

#### 3단계: 필수 Credentials 설정
Jenkins 관리 화면에서 다음 ID로 Credentials를 생성해야 합니다.
*   `docker-registry-credentials`: Docker Registry 접속용 Username/Password.
*   `kubeconfig-file`: 배포 대상(Server B) 접근을 위한 Kubeconfig 파일 (Secret File).

---

## 🛠️ CI Runner 이미지 빌드 (관리자용)

이 섹션은 Mendix 개발자가 아닌, **CI/CD 인프라 관리자**를 위한 내용입니다.
이 리포지토리(`ci-runner`) 자체의 파이프라인은 Mendix 빌드에 사용될 **Base Runner 이미지**를 빌드합니다.

### Dockerfile
루트의 `Dockerfile`은 다음 도구들을 포함한 이미지를 생성합니다.
*   **Docker CLI & Docker Compose**: DinD 빌드 수행용.
*   **Python 3 & Dependencies**: `build.py` 스크립트 실행용 (`pyyaml`, `jinja2`, `requests` 등).
*   **Kubectl**: 원격 클러스터 배포용.

이 이미지가 빌드되어 `gitlab.<your-domain>.com:5005/<your-username>/ci-runner:latest`로 푸시되면,
각 Mendix 프로젝트의 파이프라인이 이 이미지를 `image:` 키워드로 불러와 사용하게 됩니다.

---

## 🔧 고급 설정 및 트러블슈팅 (Configuration & Troubleshooting)

GitLab CI 및 Kubernetes 배포 환경에서 발생할 수 있는 문제와 설정 방법입니다.

### 1. GitLab CI 변수 설정 (`KUBE_CONFIG_PROD`)
GitLab Runner가 배포 대상 서버(Server B)에 접근하려면 `kubeconfig` 파일이 필요합니다.
보안을 위해 이 파일 내용을 GitLab CI 변수로 등록하여 사용합니다.

1.  **Kubeconfig 준비**: Server B(`<your-target-ip>`)의 `~/.kube/config` 파일 내용을 복사합니다.
2.  **GitLab 접속**: 프로젝트의 **Settings > CI/CD > Variables**로 이동합니다.
3.  **변수 추가**:
    *   **Key**: `KUBE_CONFIG_PROD`
    *   **Value**: (복사한 kubeconfig 내용 붙여넣기)
    *   **Type**: **File** (반드시 File 타입이어야 합니다!)
    *   **Protected/Masked**: 필요에 따라 체크.

---
---

<a name="english-version"></a>

# Mendix CI/CD Runner & Pipeline

## 📖 Overview
This project (**ci-runner**) provides a dedicated **Runner Image** for executing CI/CD pipelines for Mendix applications, along with configurations for **GitLab CI and Jenkins**.

The goal is to encapsulate the build and deployment logic within this repository (image), allowing **Mendix projects to perform CI/CD with minimal configuration** (just `.gitlab-ci.yml` or `Jenkinsfile`).

---

## 🏗️ System Architecture

An example setup for a K3s/GitLab environment is as follows:

### 1. Infrastructure
*   **Server A (Main/Gateway Node)**: `<your-gitlab-ip>`
    *   **Role**: K3s Master, Ingress Gateway, **GitLab Host**, **GitLab Runner Host**
    *   **Resources**: 32GB RAM (Recommended)
*   **Server B (Target Node)**: `<your-target-ip>`
    *   **Role**: Deployment Target (Dev/Staging Mendix App)

### 2. GitLab & Runner Setup
*   **GitLab**: Omnibus container (YAML deployment), Local hostPath storage.
    *   Access: `gitlab.<your-domain>.com`
    *   Registry: `gitlab.<your-domain>.com:5005`
*   **GitLab Runner**: Deployed via Helm Chart.
    *   **Executor**: Kubernetes
    *   **Privileged**: `true` (Required for Docker-in-Docker)
    *   **Service Account**: Enabled for RBAC.

### 3. Build Strategy
*   **DinD (Docker-in-Docker)**: Used for isolated builds securely (instead of DooD).
*   **Multi-Stage Build**:
    1.  **Builder Image**: Compiles Mendix source to `.mda` artifact.
    2.  **Runtime Image**: Copies artifact to a lightweight runtime image.
*   **Remote Deploy**:
    *   Runner (Server A) pushes image to Registry.
    *   Runner deploys to Server B using `kubectl` with Server B's kubeconfig.

---

## 🚀 Tutorial

You can configure CI/CD for your Mendix project using either **GitLab CI** or **Jenkins**.
**(Recommended) GitLab CI is optimized for the current infrastructure.**

### ✅ Option 1: GitLab CI (Recommended)

To use GitLab CI, you only need to copy **two items** to your Mendix project root.

#### Step 1: Copy Configuration Files
1.  Copy **`gitlab/.gitlab-ci.yml`** from this repository to the **root** of your Mendix project.
2.  Copy the entire **`k8s/` folder** from this repository to the **root** of your Mendix project.

#### Step 2: Verify Project Structure
Your Mendix project should look like this:
```text
MyMendixProject/
├── .git/
├── .gitlab-ci.yml       <-- (Copied) Defines runner image and pipeline
├── k8s/                 <-- (Copied) Deployment manifests
│   ├── mendix-app.yaml
│   └── postgres.yaml
├── theme/
├── javasource/
└── MyMendixApp.mpr
```

#### Step 3: Run (Push)
Push your code to GitLab. The pipeline will run automatically:
1.  **Build Base Images**: Prepares buildpack images using `ci-runner` repo (Cached).
2.  **Build Mendix App**: Builds source into Docker image and pushes to registry.
3.  **Deploy**: Deploys to Server B using `k8s/mendix-app.yaml`.

---

### ⚠️ Option 2: Jenkins (Alternative)

> **Note**: The Jenkins pipeline is currently under development/testing and may not function properly.

To use Jenkins, use the `Jenkinsfile`.

#### Step 1: Copy Configuration Files
1.  Copy **`jenkins/Jenkinsfile`** from this repository to the **root** of your Mendix project.
2.  Copy the **`k8s/` folder** as well.

#### Step 2: Configure Jenkins Job
1.  Create a **New Pipeline Job**.
2.  **SCM**: Git (Connect to your Mendix Project).
3.  **Script Path**: `Jenkinsfile`

#### Step 3: Configure Credentials (Required)
Add the following credentials in Jenkins:
*   `docker-registry-credentials`: Username/Password for Docker Registry.
*   `kubeconfig-file`: Kubeconfig file for Server B (Secret File).

---

## 🛠️ CI Runner Image Build (For Admins)

This section is for **Infrastructure Admins**, not Mendix Developers.
The pipeline in this repository (`ci-runner`) builds the **Base Runner Image**.

### Dockerfile
The root `Dockerfile` creates an image containing:
*   **Docker CLI & Docker Compose**: For DinD builds.
*   **Python 3 & Dependencies**: For running `build.py` (`pyyaml`, `jinja2`, etc.).
*   **Kubectl**: For remote deployment.

Once built and pushed to `gitlab.<your-domain>.com:5005/<your-username>/ci-runner:latest`, it is used by Mendix projects via the `image:` keyword.
