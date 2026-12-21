import 'package:flutter_kaiyaletz/features/auth/model/login_response_model.dart';
import 'package:flutter_kaiyaletz/features/job/models/single_job_reponse_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Server responses seen on the emulator run that used to crash the app.
void main() {
  final job = {
    '_id': 'j1',
    'jobRef': 'JOB-1',
    'ownerId': 'o1',
    'date': '2026-12-20T18:00:00.000Z',
    'customerName': 'Test',
    'propertyAddress': '1 St',
    'phoneNumber': '1',
    'emailAddress': 'c@x.test',
    'status': 'New',
    'currentStep': 1,
    'createdAt': '2026-12-21T00:00:00.000Z',
  };

  test('job with populated assignedTo (staff-created job) parses', () {
    final j = SingleJobResponseModel.fromJson({
      ...job,
      'assignedTo': {'_id': 's1', 'firstName': 'Sam', 'email': 's@x.test'},
    });
    expect(j.assignedTo, 's1');
  });

  test('job with plain id assignedTo parses', () {
    expect(SingleJobResponseModel.fromJson({...job, 'assignedTo': 's1'}).assignedTo, 's1');
    expect(SingleJobResponseModel.fromJson({...job, 'assignedTo': null}).assignedTo, isNull);
  });

  test('extra keys from a newer server do not break parsing', () {
    expect(SingleJobResponseModel.fromJson({...job, 'futureField': 1}).id, 'j1');
    final u = UserModel.fromJson({
      '_id': 'u1',
      'firstName': 'Sam',
      'lastName': 'S',
      'email': 's@x.test',
      'phoneNumber': '5551234',
      'address': '',
      'profileImage': {'public_id': '', 'url': ''},
      'ownerId': 'o1',
      'isEmailVerified': true,
      'notifications': {'push': true, 'loan': false, 'transaction': false, 'fund': true, 'support': false},
      'role': 'staff',
      'companyName': 'Demo Kitchens',
      'accessToken': 'a',
      'refreshToken': 'r',
    });
    expect(u.email, 's@x.test');
  });
}
