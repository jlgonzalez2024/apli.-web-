# /sabores_del_rio_flask/app.py

from flask import Flask, render_template, request, redirect, url_for, flash
import mysql.connector
from flask_login import LoginManager, UserMixin, login_user, logout_user, login_required, current_user
from werkzeug.security import generate_password_hash, check_password_hash
import datetime

# Inicialización de la Aplicación
app = Flask(__name__)
app.secret_key = 'tu_clave_super_secreta' # Necesario para sesiones y flash
app.config['MYSQL_HOST'] = 'localhost'
app.config['MYSQL_USER'] = 'root'
app.config['MYSQL_PASSWORD'] = '' # ¡REEMPLAZA CON TU CONTRASEÑA DE MYSQL!
app.config['MYSQL_DB'] = 'sabores_del_rio'

# Inicialización de Flask-Login
login_manager = LoginManager()
login_manager.init_app(app)
login_manager.login_view = 'login' # Redirige aquí si se intenta acceder a una ruta protegida

# --- FUNCIONES DE CONEXIÓN Y UTILIDAD ---

def get_db_connection():
    """Establece y retorna la conexión a MySQL."""
    try:
        conn = mysql.connector.connect(
            host=app.config['MYSQL_HOST'],
            user=app.config['MYSQL_USER'],
            password=app.config['MYSQL_PASSWORD'],
            database=app.config['MYSQL_DB']
        )
        return conn
    except mysql.connector.Error as err:
        print(f"Error al conectar a MySQL: {err}")
        flash('Error de conexión a la base de datos.', 'danger')
        return None

# --- MODELO DE USUARIO (Para Flask-Login) ---

class Usuario(UserMixin):
    def __init__(self, id_usuario, nombre, email):
        self.id_usuario = id_usuario
        self.nombre = nombre
        self.email = email
    
    def get_id(self):
        return str(self.id_usuario)

@login_manager.user_loader
def load_user(user_id):
    conn = get_db_connection()
    if conn is None: return None
    cursor = conn.cursor()
    cursor.execute('SELECT id_usuario, nombre, email FROM usuarios WHERE id_usuario = %s', (user_id,))
    user_data = cursor.fetchone()
    cursor.close()
    conn.close()
    if user_data:
        return Usuario(user_data[0], user_data[1], user_data[2])
    return None

# --- RUTAS DE AUTENTICACIÓN (LOGIN) ---

@app.route('/register', methods=['GET', 'POST'])
def register():
    # Aquí usarías render_template('register.html')
    if request.method == 'POST':
        nombre = request.form['nombre']
        email = request.form['email']
        password = request.form['password']
        
        hashed_password = generate_password_hash(password)
        
        conn = get_db_connection()
        if conn is None: return redirect(url_for('register'))
        cursor = conn.cursor()
        
        try:
            cursor.execute('INSERT INTO usuarios (nombre, email, password) VALUES (%s, %s, %s)', (nombre, email, hashed_password))
            conn.commit()
            flash('Registro exitoso. ¡Inicia sesión!', 'success')
            return redirect(url_for('login'))
        except mysql.connector.Error:
            flash('Error: El email ya está registrado o datos inválidos.', 'danger')
        finally:
            cursor.close()
            conn.close()
            
    return "<h1>Registro de Usuario</h1><form method='POST'>Nombre: <input name='nombre'><br>Email: <input name='email'><br>Password: <input type='password' name='password'><br><button type='submit'>Registrar</button></form>"

@app.route('/login', methods=['GET', 'POST'])
def login():
    # Aquí usarías render_template('login.html')
    if request.method == 'POST':
        email = request.form['email']
        password = request.form['password']
        
        conn = get_db_connection()
        if conn is None: return redirect(url_for('login'))
        cursor = conn.cursor()
        
        cursor.execute('SELECT id_usuario, nombre, email, password FROM usuarios WHERE email = %s', (email,))
        user_data = cursor.fetchone()
        cursor.close()
        conn.close()
        
        if user_data and check_password_hash(user_data[3], password):
            user = Usuario(user_data[0], user_data[1], user_data[2])
            login_user(user)
            flash(f'Bienvenido, {user.nombre}!', 'success')
            return redirect(url_for('clientes'))
        else:
            flash('Email o contraseña incorrectos.', 'danger')
            
    return "<h1>Iniciar Sesión</h1><form method='POST'>Email: <input name='email'><br>Password: <input type='password' name='password'><br><button type='submit'>Ingresar</button></form>"

@app.route('/logout')
@login_required
def logout():
    logout_user()
    flash('Sesión cerrada.', 'info')
    return redirect(url_for('login'))

# --- RUTAS PRINCIPALES ---

@app.route('/')
def home():
    return redirect(url_for('clientes'))


# --- CRUD CLIENTE ---

# C y R (Crear y Leer)
@app.route('/clientes')
@login_required
def clientes():
    conn = get_db_connection()
    if conn is None: return render_template('clientes.html', clientes=[])
    cursor = conn.cursor(dictionary=True)
    cursor.execute('SELECT * FROM CLIENTE ORDER BY apellido, nombre')
    clientes_lista = cursor.fetchall()
    cursor.close()
    conn.close()
    return render_template('clientes.html', clientes=clientes_lista)

@app.route('/cliente/crear', methods=['GET', 'POST'])
@login_required
def crear_cliente():
    if request.method == 'POST':
        nombre = request.form['nombre']
        apellido = request.form['apellido']
        telefono = request.form['telefono']
        email = request.form['email']

        conn = get_db_connection()
        if conn is None: return redirect(url_for('clientes'))
        cursor = conn.cursor()
        
        try:
            cursor.execute('INSERT INTO CLIENTE (nombre, apellido, telefono, email) VALUES (%s, %s, %s, %s)', (nombre, apellido, telefono, email))
            conn.commit()
            flash('Cliente registrado.', 'success')
            return redirect(url_for('clientes'))
        except mysql.connector.Error:
            flash('Error: El email o teléfono ya están registrados o datos inválidos.', 'danger')
        finally:
            cursor.close()
            conn.close()
            
    # Aquí usarías render_template('cliente_form.html')
    return "<h1>Formulario de Creación de Cliente</h1><form method='POST'>...</form>" # Usarás la plantilla real


# U (Actualizar)
@app.route('/cliente/editar/<int:id>', methods=['GET', 'POST'])
@login_required
def editar_cliente(id):
    conn = get_db_connection()
    if conn is None: return redirect(url_for('clientes'))
    cursor = conn.cursor(dictionary=True)

    if request.method == 'POST':
        nombre = request.form['nombre']
        apellido = request.form['apellido']
        telefono = request.form['telefono']
        email = request.form['email']

        try:
            cursor.execute('UPDATE CLIENTE SET nombre = %s, apellido = %s, telefono = %s, email = %s WHERE id_cliente = %s', (nombre, apellido, telefono, email, id))
            conn.commit()
            flash('Cliente actualizado.', 'success')
            return redirect(url_for('clientes'))
        except mysql.connector.Error:
            flash('Error al actualizar: datos duplicados o inválidos.', 'danger')
        finally:
            conn.close()
    
    cursor.execute('SELECT * FROM CLIENTE WHERE id_cliente = %s', (id,))
    cliente = cursor.fetchone()
    conn.close()

    if cliente is None:
        flash('Cliente no encontrado.', 'danger')
        return redirect(url_for('clientes'))

    # Aquí usarías render_template('cliente_form.html', cliente=cliente)
    return f"<h1>Editar Cliente {cliente['nombre']}</h1><form method='POST'>...</form>" # Usarás la plantilla real

# D (Eliminar)
@app.route('/cliente/eliminar/<int:id>', methods=['POST'])
@login_required
def eliminar_cliente(id):
    conn = get_db_connection()
    if conn is None: return redirect(url_for('clientes'))
    cursor = conn.cursor()
    
    try:
        # Intenta eliminar el cliente
        cursor.execute('DELETE FROM CLIENTE WHERE id_cliente = %s', (id,))
        conn.commit()
        flash('Cliente eliminado.', 'warning')
    except mysql.connector.IntegrityError:
        # Maneja la restricción de clave foránea (si el cliente tiene pedidos)
        flash('No se puede eliminar el cliente porque tiene pedidos asociados.', 'danger')
    except Exception as e:
        flash(f'Error al eliminar: {e}', 'danger')
    finally:
        cursor.close()
        conn.close()
    
    return redirect(url_for('clientes'))

# --- RUTAS ADICIONALES (Relaciones) ---

@app.route('/cliente/pedidos/<int:id_cliente>')
@login_required
def ver_pedidos(id_cliente):
    conn = get_db_connection()
    if conn is None: return render_template('pedidos.html', pedidos=[], cliente={})
    cursor = conn.cursor(dictionary=True)
    
    # 1. Obtener datos del cliente
    cursor.execute('SELECT id_cliente, nombre, apellido FROM CLIENTE WHERE id_cliente = %s', (id_cliente,))
    cliente = cursor.fetchone()
    
    # 2. Obtener pedidos del cliente
    cursor.execute('SELECT * FROM PEDIDO WHERE id_cliente = %s ORDER BY fecha_hora DESC', (id_cliente,))
    pedidos_lista = cursor.fetchall()
    
    conn.close()
    
    if cliente is None:
        flash('Cliente no encontrado.', 'danger')
        return redirect(url_for('clientes'))
        
    return render_template('pedidos.html', cliente=cliente, pedidos=pedidos_lista)


if __name__ == '__main__':
    app.run(debug=True)
