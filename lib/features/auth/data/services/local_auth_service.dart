import '../../../../app/home/app_data_controller.dart';
import '../../domain/entities/auth_user.dart';

class LocalAuthService {
  const LocalAuthService(this.controller);

  final AppDataController controller;

  bool get hasAdmin => controller.hasAdmin;

  Future<AuthUser?> authenticate({
    required String username,
    required String password,
  }) async {
    final worker = controller.authenticateUser(
      username: username,
      password: password,
    );
    if (worker == null) {
      return null;
    }
    return _userFromWorker(worker);
  }

  Future<bool> createInitialAdmin({
    required String username,
    required String name,
    required String password,
  }) async {
    return controller.createInitialAdminPersisted(
      username: username,
      name: name,
      password: password,
    );
  }

  AuthUser _userFromWorker(WorkerItem worker) {
    return AuthUser(
      userId: worker.id,
      username: worker.username,
      displayName: worker.name,
      isAdmin: worker.isAdmin,
      permissions: worker.permissions,
    );
  }
}
