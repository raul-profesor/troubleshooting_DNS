# Laboratorio de Troubleshooting DNS (Práctica 4.1 — UD4)

Laboratorio automatizado de resolución de averías DNS sobre AWS, construido a
partir del enunciado `troubleshooting_dns.odt`.

**Terraform** crea la infraestructura. **Ansible** configura el software
correctamente y después **lo rompe** con 2 o 3 errores sorteados al azar. El alumno
recibe un entorno que *parece* funcionar pero no funciona, y su trabajo es
diagnosticarlo y corregirlo.

> 📖 **[Guía de resolución para el profesor →](GUIA_RESOLUCION.md)**
> Qué error se introduce exactamente, dónde, y cómo se soluciona. Orden de
> diagnóstico y rúbrica.
>
> 📋 **[Enunciado práctico para el alumno →](INCIDENCIAS.md)**
> Cómo comprobar la web por IP, cómo consultar y cambiar el DNS en el cliente
> Linux, las fichas de incidencia y los criterios de evaluación.
> **Sin soluciones.**

---

## 1. Qué hace

Un solo comando despliega tres máquinas y las deja rotas:

```bash
make deploy
```

```mermaid
flowchart LR
    subgraph Workstation["Estación de trabajo"]
        Terraform["Terraform<br/>(infraestructura)"]
        Ansible["Ansible<br/>(configura y ROMPE)"]
    end

    subgraph VPC["VPC por defecto (10.0.0.0/16)"]
        DNS["DNS<br/>Debian 12<br/>BIND9 :53"]
        Web["WEB<br/>Amazon Linux 2023<br/>nginx :80"]
        Client["CLIENTE<br/>Debian 12"]
    end

    Terraform --> DNS
    Terraform --> Web
    Terraform --> Client
    Ansible --> DNS
    Ansible --> Web
    Ansible --> Client
```

- **Dominio:** `campeones-ironman.daw` (el de la práctica 4.1)
- **Servidor web:** `www.campeones-ironman.daw`
- **Aplicación:** los 10 mejores del Mundial de IRONMAN, con fotos

---

## 2. Los escenarios del laboratorio

Se implementan los escenarios **1, 2, 3, 4, 5, 7 y 8** del enunciado. Se
excluyen el **6** (TTL/serial/caché), el **9** (DNS recursivo abierto) y el
**10** (maestro/esclavo).

> **Qué error se introduce en cada despliegue, cómo se diagnostica y cómo se
> corrige está en [`GUIA_RESOLUCION.md`](GUIA_RESOLUCION.md).**
> **No entregue ese fichero al alumno.** El alumno recibe únicamente
> [`INCIDENCIAS.md`](INCIDENCIAS.md), con el enunciado práctico y las fichas
> de incidencia, sin soluciones.

En cada despliegue se sortean **2 o 3 escenarios** de entre los que pueden
coexistir sin que uno tape el síntoma de otro.

| Tipo de combinación | Combinaciones | Probabilidad |
|---|---|---|
| **3 errores** (terna) | 5 | 36 % |
| **2 errores** (par) | 9 | 64 % |

Lo normal es que el alumno reciba **2 errores**; una de cada tres veces, **3**.
El enunciado (`INCIDENCIAS.md`) no dice cuántos son: el alumno lo descubre al
diagnosticar.

La tabla de compatibilidad completa y la frecuencia con la que sale cada
escenario están documentadas en la guía de resolución.

Para ver qué se ha introducido en el despliegue actual:

```bash
make solution           # uso exclusivo del profesor
```

La tabla de compatibilidad vive en `scripts/select_errors.sh` y `make check` la
valida.

---

## 3. Requisitos previos

| Herramienta | Versión | Para qué |
|---|---|---|
| [Terraform](https://developer.hashicorp.com/terraform/downloads) | ≥ 1.5 | Crear las EC2, los security groups y las claves |
| [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html) | ≥ 2.15 | Configurar BIND9, nginx y la web; inyectar los errores |
| AWS CLI | v2 | Para el escenario 7 (el alumno inspecciona y corrige el SG) |
| Cuenta AWS | — | Con una **VPC por defecto** y una subred **pública** con salida a Internet |

Credenciales de AWS en `~/.aws/credentials` o por variables de entorno
(`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`).

!!! warning "Región"
    El laboratorio se despliega en **`us-east-1` (Norte de Virginia)**, que es
    la región por defecto en `terraform/environments/dns-lab.tfvars`. En las
    cuentas de AWS Academy el rol de `voclabs` **solo** autoriza esa región:
    en cualquier otra, las llamadas a `DescribeImages`, `DescribeVpcs` y
    `DescribeAvailabilityZones` fallan con `UnauthorizedOperation`. Para usar
    otra región hay que tener permisos para esas acciones y cambiar
    `aws_region` en el `.tfvars`.

!!! warning "Coste"
    El laboratorio lanza **3 EC2 `t3.small`**. Destruye la infraestructura al
    terminar (`make destroy`) o los costes siguen corriendo.

!!! warning "`make clean` no borra nada en AWS"
    `make clean` solo borra ficheros locales, pero **no destruye** lo que ya
    hay desplegado: si borras el estado de Terraform, las EC2 y los security
    groups quedan huérfanos en AWS y **siguen cobrando**. Por eso `make clean`
    se niega a borrar el estado si existe; ejecuta antes `make destroy`, o usa
    `make clean-force` si sabes lo que haces.

---

## 4. Despliegue

```bash
make help              # Lista los objetivos disponibles
make deploy            # Sortea 2 o 3 errores, crea la infra y la deja rota
make output            # IPs, dominio y errores introducidos
make errors            # Combinaciones válidas y la actual
make test              # Verifica los 7 errores contra un BIND9 real (Docker)
make destroy           # Destruye la infraestructura
make clean             # Borra los ficheros locales (no toca AWS)
make check             # Valida todo SIN tocar AWS
```

> Al terminar, `make deploy` no muestra las IPs ni el dominio. Los outputs
> de Terraform que contienen datos del laboratorio son `sensitive`, así que el
> bloque `Outputs:` que imprime `terraform apply` los muestra como
> `<sensitive>`. Esa información se consulta con `make output`.

### Forzar una combinación concreta

```bash
make deploy ERRORS=3,4,5    # una terna
make deploy ERRORS=3,4       # un par
```

Si la combinación es inválida, el despliegue **se detiene** explicando el
enmascaramiento. El error 2 solo puede desplegarse en solitario:

```bash
make deploy ERRORS=2
```

### Ver la combinación actual

```bash
make solution           # uso exclusivo del profesor
```

> `make output` (el comando que ve el alumno) **no** muestra los errores
> introducidos: los filtra de la salida de Terraform.

---

## 5. La web de IRONMAN

El servidor web sirve una aplicación estática con los **10 mejores del Mundial de
IRONMAN** (por número de títulos), con fotos de Wikimedia Commons.

- **HTML + CSS + JS puros**, sin backend ni Docker: el único servicio que puede
  fallar es nginx, así que cuando la web no carga el problema es **DNS o
  nginx**, nunca "el runtime".
- **Sin CDN ni fuentes externas**: la web funciona **aunque el DNS esté roto**,
  accediendo por IP. Eso es justamente lo que permite distinguir los
  escenarios 3 y 8.
- **17 fotografías** con licencia libre y atribución en
  [`app/CREDITS.md`](app/CREDITS.md).
- Los atletas sin foto disponible (Peter Reid, Lori Bowden, Sylviane Puntous)
  se muestran con una **tarjeta de iniciales** generada en CSS, en lugar de
  sustituirles por la foto de otro.

Datos: [Wikipedia](https://en.wikipedia.org/wiki/Ironman_World_Championship).

### De dónde sale la web: GitHub

La aplicación **no se copia desde este checkout**: el servidor web la **clona de
su propio repositorio de GitHub**, como pide el enunciado de la práctica 4.1
("copiar la aplicación al servidor desde un repositorio de GitHub").

```mermaid
flowchart TD
    GitHub["GitHub<br/>raul-profesor/Ironman_web_troubleshooting_DNS"]
    Clone["/opt/ironman-app<br/>clon en el servidor web"]
    Nginx["/var/www/ironman<br/>lo que sirve nginx"]

    GitHub -->|"git clone<br/>rama main, HTTPS, sin credenciales"| Clone
    Clone -->|"copia de Ansible<br/>normaliza propietario y permisos"| Nginx
```

El flujo del despliegue es:

1. El rol `common` instala `git` en las tres máquinas.
2. El rol `webapp` clona el repositorio en `/opt/ironman-app` con
   `ansible.builtin.git` (idempotente: si ya existe, sincroniza con el remoto).
3. El contenido del clon se copia a `/var/www/ironman`, que es el `root` del
   virtual host de nginx.

El clon se **conserva** en el servidor: permite comprobar qué commit se ha
desplegado.

```bash
# En el servidor web: qué versión está sirviendo
git -C /opt/ironman-app log -1 --oneline
```

Para actualizar la web tras un cambio: editar `app/` en este proyecto, subirlo
al repositorio de GitHub y volver a ejecutar `make configure` (o `make deploy`).

```bash
# Publicar los cambios de la app
rsync -a --delete app/ /ruta/a/clon/Ironman_web_troubleshooting_DNS/
git -C /ruta/a/clon/Ironman_web_troubleshooting_DNS commit -am "..." && \
  git -C /ruta/a/clon/Ironman_web_troubleshooting_DNS push
```

---

## 6. Estructura del proyecto

```text
automatizacion.P4.1/
├── Makefile                          # orquestación (deploy/apply/configure/…)
├── scripts/select_errors.sh          # sorteo + tabla de compatibilidad
│
├── terraform/
│   ├── versions.tf                   # required_version y providers
│   ├── providers.tf                  # VPC/subred por defecto
│   ├── ami.tf                        # AMIs de Debian 12 y Amazon Linux 2023
│   ├── keys.tf                       # par de claves SSH (tls + local)
│   ├── security_groups.tf            # SG de DNS, web y cliente
│   ├── instances.tf                  # las 3 EC2
│   ├── variables.tf                  # variables + validación de la terna
│   ├── outputs.tf                    # outputs + INVENTARIO DE ANSIBLE
│   ├── environments/dns-lab.tfvars   # configuración del laboratorio
│   └── modules/instances/            # módulo reutilizable de EC2
│
├── ansible/
│   ├── ansible.cfg
│   ├── inventory/
│   │   ├── hosts.ini.example          # inventario manual (por si no usas Terraform)
│   │   └── group_vars/{all,dns,web,client}.yml
│   ├── playbooks/deploy.yml
│   └── roles/
│       ├── common/                   # preparación base
│       ├── bind9/                    # configuración CORRECTA de BIND9
│       ├── webapp/                   # la web de IRONMAN + nginx
│       ├── client_linux/             # el cliente de consultas
│       └── inject_errors/            # ROMPE la instalación (aquí está el catálogo)
│
├── app/                              # la web (fuente local; se despliega desde GitHub)
│   ├── index.html
│   ├── css/style.css
│   ├── js/{data.js,app.js}
│   ├── img/                          # 17 fotos + manifest.json
│   └── CREDITS.md
│
├── tests/                            # verificacion de los errores (Docker, sin AWS)
│   ├── run_tests.sh                  # make test
│   ├── verify_injected_errors.py     # los 7 errores
│   └── verify_error4_modes.sh        # los 3 modos del error 4
│
├── GUIA_RESOLUCION.md                # SOLUCIONES — solo profesor
├── INCIDENCIAS.md                    # enunciado practico — para el alumno
└── docs/superpowers/                 # especificación y plan de diseño
```

### El nexo entre Terraform y Ansible

Terraform conoce las IPs reales de las instancias, así que **genera el
inventario de Ansible** (`ansible/inventory/hosts.ini`) con ellas y con la
terna de errores sorteada. No hay que mantener IPs a mano.

---

## 7. Qué hace cada parte

**Terraform** (`make apply`):

- Crea el par de claves SSH (provider `tls` + `local`, permisos 0600).
- Crea los security groups: `dns-sg`, `web-sg`, `client-sg`.
- Lanza 3 EC2 (`t3.small`): Debian 12 (DNS), Amazon Linux 2023 (web),
  Debian 12 (cliente).
- Genera `ansible/inventory/hosts.ini` con las IPs y los errores.

**Ansible** (`make configure`):

- `common`: preparación base en las tres máquinas (incluye `git`, necesario
  para clonar la aplicación).
- `bind9`: instala BIND9 y despliega la configuración **correcta**
  (`named.conf.options`, `named.conf.local` y las dos zonas), validándola con
  `named-checkconf` y `named-checkzone`. La configuración declara
  `recursion yes;` de forma explícita, con la recursión restringida a la
  subred del laboratorio mediante la ACL `confiables`.
- `webapp`: **clona la web de IRONMAN desde GitHub**, la copia a
  `/var/www/ironman`, despliega el virtual host de nginx y comprueba que
  responde 200.
- `client_linux`: instala las herramientas de diagnóstico y configura el
  resolver del cliente.
- `inject_errors`: **introduce los errores sorteados** y **verifica** cada uno con un
  `assert`. Si la verificación falla, el despliegue se detiene.

---

## 8. Verificación

```bash
# La web responde, aunque el DNS esté roto
curl -sS -o /dev/null -w "%{http_code}\n" http://IP_PUBLICA_WEB/

# El servidor DNS responde (o no)
dig @IP_PRIVADA_DNS www.campeones-ironman.daw A

# Los errores introducidos (solo el profesor)
make solution
```

`make check` valida **sin tocar AWS**: `terraform fmt -check`, `terraform
validate`, el `--syntax-check` de Ansible y la **tabla de combinaciones
válidas**.

### Tests de los errores (`make test`)

`make test` levanta un **contenedor Docker con BIND9 real** y comprueba que
cada error se introduce bien y produce el sintoma esperado, **sin romper el
resto del servicio**:

```bash
make test
```

```
# ERROR 1: la zona directa no se carga
  status dig www.campeones-ironman.daw A = SERVFAIL
  -> OK: la zona no se carga -> SERVFAIL
# ERROR 5: recursion desactivada
  status www.google.com A    = REFUSED
  status www.campeones-ironman.daw A     = NOERROR
  -> OK: la zona propia resuelve y la externa no
# ERROR 8: entrada obsoleta en el hosts del cliente
  getent hosts www.campeones-ironman.daw = 10.0.0.250
  -> OK: el hosts tiene prioridad sobre el DNS
...
✓ Todos los tests pasan
```

Los tests **no copian** la lógica de inyección: extraen el bloque Python del
propio rol `inject_errors` y lo ejecutan, de modo que prueban el código real.
Ver [`tests/README.md`](tests/README.md). **No requiere AWS ni credenciales.**

---

## 9. Problemas frecuentes

| Síntoma | Causa | Solución |
|---|---|---|
| `ExpiredToken` en `terraform plan` | Credenciales AWS caducadas | `aws sso login` o renueva las claves |
| `Connection refused` en `ansible-playbook` | Las instancias aún no aceptan SSH | Ya se espera automáticamente; si persiste, revisa el SG de la instancia |
| `No such file or directory` al conectar por SSH | La clave no tiene permisos 600 | `chmod 600 terraform/.ssh/*.pem` |
| `Host key verification failed` | La instancia se recreó | `ssh-keygen -f ~/.ssh/known_hosts -R "<ip>"` |
| `apt` se queja de un lock | cloud-init todavía trabajando | Espera un minuto y reintenta |
| El inventario sale vacío | `terraform apply` no se ha ejecutado | `make apply` |
| `role 'bind9' was not found` | `ansible.cfg` no se encuentra | Usa `make`, o `cd ansible` antes de `ansible-playbook` |
| `named-checkzone` falla con la zona inversa | La zona no corresponde a la subred real | Ajusta `network_cidr` en `environments/dns-lab.tfvars` |
| El SG del DNS no tiene reglas de 53 | **Es el error 7, a propósito** | El alumno debe abrirlo (ver `GUIA_RESOLUCION.md`) |
| La web no carga y el DNS va bien | nginx | `journalctl -u nginx -n 30` en el servidor web |
| `InsufficientInstanceCapacity` | Capacidad agotada en la región | Cambia `instance_type` o de región |

---

## 10. Limpieza

```bash
make destroy           # destruye la infraestructura (y para los costes)
make clean             # borra solo los ficheros locales
```

---

## 11. Referencias

- Enunciado del laboratorio: [`../troubleshooting_dns.odt`](../troubleshooting_dns.odt)
- Práctica 4.1 — Configuración de un servidor DNS:
  <https://raul-profesor.github.io/Despliegue/Tema4/P4.1-DNS/>
- Apuntes del tema de DNS: <https://raul-profesor.github.io/Despliegue/Tema4/dns/>
- Datos de medallistas: <https://en.wikipedia.org/wiki/Ironman_World_Championship>
- Fotos: Wikimedia Commons (ver [`app/CREDITS.md`](app/CREDITS.md))
- Patrón de automatización de referencia:
  `../../Examen_practico_UD2_UD3/automatizacion.P3.4/`
