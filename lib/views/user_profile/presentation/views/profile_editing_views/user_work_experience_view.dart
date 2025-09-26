import 'dart:developer' as developer show log;

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/svg.dart';
import 'package:job_portal/injection_container.dart';
import 'package:job_portal/views/detailed_signup_student/domain/repository/detailed_signup_repository.dart';
import 'package:job_portal/views/post_opportunities/presentation/bloc/opportunity_bloc.dart';
import 'package:job_portal/views/post_opportunities/presentation/bloc/opportunity_event.dart';
import 'package:job_portal/views/post_opportunities/presentation/bloc/opportunity_state.dart';
import 'package:job_portal/views/user_profile/data/data_sources/profile_api_service.dart';
import '../../../../../Widgets/widgets.dart';
import '../../../../../utils/resourses/data_state.dart';
import '../../../../../utils/storage/shared_preference.dart';
import '../../../../../utils/upload_file_get_url/presentation/bloc/upload_file_bloc.dart';
import '../../../../../utils/upload_file_get_url/presentation/bloc/upload_file_event.dart';
import '../../../../../utils/upload_file_get_url/presentation/bloc/upload_file_state.dart';
import '../../../../detailed_signup_student/data/model/job_roles_response.dart';
import '../../../../detailed_signup_student/presentation/views/signup_as_anyone_view.dart';
import 'package:job_portal/views/post_opportunities/domain/entities/master_data_entity.dart';
import '../../../domain/entities/user_details_entity.dart';

class UserExperienceApprovalScreen extends StatefulWidget {
  final List<UserExperienceEntity> userExperience;
  const UserExperienceApprovalScreen({super.key, required this.userExperience});

  @override
  State<UserExperienceApprovalScreen> createState() =>
      _UserExperienceApprovalScreenState();
}

class _UserExperienceApprovalScreenState extends State<UserExperienceApprovalScreen> {
  final TextEditingController searchJobfieldController = TextEditingController();
  bool _isLoadingJobRoles = false;
  List<String> workedCompanyList = [];
  List<JobExperienceFillingCardData> jobExperienceControllers = [];
  Map<String, PlatformFile> experienceProofs = {};
  List<String> allJobRoles = [];

  List<CompanyItem> _allCompanies = [];
  List<JobRoleItem> _allJobRoles = [];
  Map<String, bool> isUploadComplete = {};

  final _formKey = GlobalKey<FormState>();

  String? _lastUploadedCompany;
  Map<String, String> uploadedCertificateUrls = {};

  @override
  void initState() {
    super.initState();

    for (var exp in widget.userExperience) {
      if (exp.current_company != null) {
        workedCompanyList.add(exp.current_company!);

        if (exp.experienceCertificate != null &&
            exp.experienceCertificate != "no_file.pdf" &&
            exp.experienceCertificate!.isNotEmpty) {
          uploadedCertificateUrls[exp.current_company!] = exp.experienceCertificate!;
          developer.log("Intialized existing cert URL for ${exp.current_company}: ${exp.experienceCertificate}");
        }

        jobExperienceControllers.add(JobExperienceFillingCardData(
          company_name: exp.current_company!,
          jobRoleController: TextEditingController(text: exp.current_job_role),
          start_year: TextEditingController(text: exp.start_date),
          end_year: TextEditingController(text: exp.end_date ?? ''),
          currentCTC: TextEditingController(text: '123123'),
          expProof: exp.experienceCertificate,
        ));
      }
    }
    _loadJobRoles();
    context.read<OpportunityBloc>().add(const LoadMasterDataEvent());
  }

  Future<void> _loadJobRoles() async {
    setState(() {
      _isLoadingJobRoles = true;
    });

    try {
      final repository = sl<DetailedSignupRepository>();
      final result = await repository.getJobRoles();

      if (result is DataSuccess<JobRolesListResponse>) {
        allJobRoles = result.data!.jobRoles;
        developer.log('Fetched roles: $allJobRoles');
      } else {
        developer.log('Failed to fetch job roles: ${result.error}');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to load job roles.')),
          );
        });
      }
    } catch (e, s) {
      developer.log('Exception fetching job roles: $e', stackTrace: s);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error loading job roles.')),
        );
      });
    } finally {
      setState(() {
        _isLoadingJobRoles = false;
      });
    }
  }

  @override
  void dispose() {
    searchJobfieldController.dispose();
    for (var exp in jobExperienceControllers) {
      exp.jobRoleController.dispose();
      exp.start_year.dispose();
      exp.end_year.dispose();
      exp.currentCTC.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text("Your Experience", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      ),
      body: MultiBlocListener(
        listeners: [
          BlocListener<UploadFileBloc, UploadFileState>(
            listener: (context, state) {
              if (state is UploadFileLoaded) {
                final rawUrls = state.uploadFileEntity.url;
                String? url = rawUrls.isNotEmpty ? rawUrls[0] : null;

                if (url == null || url.isEmpty) {
                  developer.log("❌ Upload succeeded but URL is invalid: $rawUrls");
                  _handleUploadFailure();
                  return;
                }

                final companyName = _lastUploadedCompany;
                if (companyName == null) {
                  developer.log("⚠️ Upload completed but no company tracked!");
                  return;
                }

                developer.log("✅ Upload success for $companyName → URL: $url");

                uploadedCertificateUrls[companyName] = url;
                isUploadComplete[companyName] = true;

                final index = jobExperienceControllers.indexWhere((e) => e.company_name == companyName);
                if (index != -1) {
                  setState(() {
                    jobExperienceControllers[index].expProof = url;
                  });
                }

                _lastUploadedCompany = null;

              } else if (state is UploadFileError) {
                developer.log("❌ Upload failed");
                _handleUploadFailure();
              }
            },
          ),
        ],
        child: BlocBuilder<OpportunityBloc, OpportunityState>(
          builder: (context, state) {
            List<String> companies = [];
            if (state is MasterDataLoaded) {
              final master = state.masterData;
              _allCompanies = (master.companies ?? [])
                  .where((c) => c.companyName != null && !c.companyName!.contains('@') && !c.companyName!.contains('.com'))
                  .toList();
              _allJobRoles = master.jobRoles ?? [];
              companies = _allCompanies.map((c) => c.companyName!).toList();
              allJobRoles = _allJobRoles.map((jr) => jr.title!).toList();
            }

            return SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Autocomplete<String>(
                        optionsBuilder: (TextEditingValue textEditingValue) {
                          if (textEditingValue.text.isEmpty) return const Iterable<String>.empty();
                          return companies.where((company) => company.toLowerCase().contains(textEditingValue.text.toLowerCase()));
                        },
                        onSelected: (selection) {
                          if (!workedCompanyList.contains(selection)) {
                            setState(() {
                              workedCompanyList.add(selection);
                              jobExperienceControllers.add(JobExperienceFillingCardData(
                                company_name: selection,
                                expProof: null,
                                jobRoleController: TextEditingController(),
                                start_year: TextEditingController(),
                                end_year: TextEditingController(),
                                currentCTC: TextEditingController(),
                              ));
                            });
                            searchJobfieldController.clear();
                          }
                        },
                        fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
                          return TextField(
                            controller: controller,
                            focusNode: focusNode,
                            decoration: InputDecoration(
                              hintText: "Select your company",
                              suffixIcon: const Icon(Icons.search),
                              fillColor: Colors.white,
                              filled: true,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 24),

                      GestureDetector(
                        onTap: () {
                          final company = searchJobfieldController.text.trim();
                          if (company.isNotEmpty && !workedCompanyList.contains(company)) {
                            setState(() {
                              workedCompanyList.add(company);
                              jobExperienceControllers.add(JobExperienceFillingCardData(
                                company_name: company,
                                expProof: null,
                                jobRoleController: TextEditingController(),
                                start_year: TextEditingController(),
                                end_year: TextEditingController(),
                                currentCTC: TextEditingController(),
                              ));
                            });
                          }
                          searchJobfieldController.clear();
                        },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: const [
                            Icon(Icons.add, color: Colors.blue),
                            SizedBox(width: 8),
                            Text("Add other company", style: TextStyle(color: Colors.blue)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: jobExperienceControllers.length,
                        itemBuilder: (context, index) {
                          final curr = jobExperienceControllers[index];

                          bool isUploading = experienceProofs.containsKey(curr.company_name) && isUploadComplete[curr.company_name] != true;
                          bool hasValidCert = uploadedCertificateUrls.containsKey(curr.company_name) ||
                              (curr.expProof != null && curr.expProof != "no_file.pdf" && curr.expProof!.isNotEmpty);

                          String certificateText = isUploading
                              ? 'Uploading...'
                              : hasValidCert
                              ? 'Certificate uploaded ✓'
                              : 'Upload Certificate';

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              JobExperienceFillingCard(
                                company_name: curr.company_name,
                                experienceProofName: certificateText,
                                jobRoleController: curr.jobRoleController,
                                start_year: curr.start_year,
                                end_year: curr.end_year,
                                currentCTC: curr.currentCTC,
                                onTapCross: () {
                                  setState(() {
                                    workedCompanyList.remove(curr.company_name);
                                    jobExperienceControllers.removeAt(index);
                                    experienceProofs.remove(curr.company_name);
                                    uploadedCertificateUrls.remove(curr.company_name);
                                    isUploadComplete.remove(curr.company_name);
                                  });
                                },
                                onTapPickCerti: () async {
                                  FilePickerResult? result = await FilePicker.platform.pickFiles(
                                    type: FileType.custom,
                                    allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
                                  );

                                  if (result != null) {
                                    final file = result.files.first;
                                    developer.log("✅ Picked file: ${file.name} (${file.size} bytes) for ${curr.company_name}");

                                    setState(() {
                                      experienceProofs[curr.company_name] = file;
                                      _lastUploadedCompany = curr.company_name;
                                      isUploadComplete[curr.company_name] = false;
                                    });

                                    // Upload using your existing UploadFileBloc
                                    try {
                                      final formData = FormData();
                                      formData.files.add(
                                        MapEntry(
                                          'certificateImage',
                                          await MultipartFile.fromFile(file.path!, filename: file.name),
                                        ),
                                      );
                                      developer.log("📤 Uploading ${file.name} for ${curr.company_name}");
                                      context.read<UploadFileBloc>().add(LoadUploadFile(formData));
                                    } catch (e, s) {
                                      developer.log("💥 Upload setup failed: $e", stackTrace: s);
                                      _handleUploadFailure();
                                    }
                                  }
                                },
                                roles: allJobRoles,
                                isCertificateUploaded: hasValidCert,
                              ),
                              const SizedBox(height: 24),
                            ],
                          );
                        },
                      ),

                      Center(
                        child: SizedBox(
                          width: 150,
                          child: nextButton(
                            title: "Save Changes",
                            onTap: () async {
                              // Check for pending uploads
                              final pendingUploads = jobExperienceControllers
                                  .where((e) => experienceProofs.containsKey(e.company_name))
                                  .where((e) => isUploadComplete[e.company_name] != true)
                                  .toList();

                              if (pendingUploads.isNotEmpty) {
                                final first = pendingUploads.first.company_name;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Please wait — uploading certificate for $first...')),
                                );
                                return;
                              }

                              if (_formKey.currentState?.validate() ?? false) {
                                await saveExperienceChanges();
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text("Please complete all fields")),
                                );
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 50),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _handleUploadFailure() {
    if (_lastUploadedCompany != null) {
      isUploadComplete[_lastUploadedCompany!] = false;
      _lastUploadedCompany = null;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Failed to upload certificate')),
    );
  }

  Future<void> saveExperienceChanges() async {
    developer.log("💾 Saving experience changes...");
    final repository = sl<ProfileApiService>();
    final userId = sl<PreferencesManager>().getUserId();

    if (userId == null || userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User ID not found')));
      return;
    }

    final experienceList = <Map<String, dynamic>>[];
    for (var e in jobExperienceControllers) {
      final company = _allCompanies.firstWhere((c) => c.companyName == e.company_name, orElse: () => CompanyItem(id: null, companyName: ''));
      final jobRole = _allJobRoles.firstWhere((jr) => jr.title == e.jobRoleController.text, orElse: () => JobRoleItem(id: null, title: '', description: ''));

      if (company.id == null) throw Exception('Invalid company: ${e.company_name}');
      if (jobRole.id == null) throw Exception('Invalid job role: ${e.jobRoleController.text}');

      String certificateUrl;
      if (uploadedCertificateUrls.containsKey(e.company_name)) {
        certificateUrl = uploadedCertificateUrls[e.company_name]!;
        developer.log("✅ Using uploaded URL for ${e.company_name}: $certificateUrl");
      } else if (e.expProof != null && e.expProof != "no_file.pdf" && e.expProof!.isNotEmpty) {
        certificateUrl = e.expProof!;
        developer.log("✅ Using existing backend URL for ${e.company_name}: $certificateUrl");
      } else {
        certificateUrl = "no_file.pdf";
        developer.log("ℹ️ No certificate for ${e.company_name}, using 'no_file.pdf'");
      }

      experienceList.add({
        "company_id": company.id,
        "job_role_id": jobRole.id,
        "start_date": e.start_year.text,
        "end_date": e.end_year.text,
        "ctc": e.currentCTC.text,
        "total_experience_years": calculateExperience(e.start_year.text, e.end_year.text),
        "experienceCertificate": certificateUrl,
      });
    }

    try {
      final result = await repository.updateUserDetailsById(userId, {"experiences": experienceList});
      if (result.response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Experience updated successfully!')));
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: ${result.response.statusMessage}')));
      }
    } catch (e, s) {
      developer.log('💥 Save error: $e', stackTrace: s);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Save failed')));
    }
  }

  int calculateExperience(String start, String end) {
    try {
      final startYear = int.parse(start);
      final endYear = end.isEmpty ? DateTime.now().year : int.parse(end);
      return endYear - startYear;
    } catch (_) {
      return 0;
    }
  }
}

class JobExperienceFillingCard extends StatefulWidget {
  final String company_name;
  final String? experienceProofName;
  final TextEditingController jobRoleController;
  final TextEditingController start_year;
  final TextEditingController end_year;
  final TextEditingController currentCTC;
  final VoidCallback onTapCross;
  final VoidCallback onTapPickCerti;
  final List<String> roles;
  final bool isCertificateUploaded;

  const JobExperienceFillingCard({
    super.key,
    required this.company_name,
    required this.experienceProofName,
    required this.jobRoleController,
    required this.start_year,
    required this.end_year,
    required this.currentCTC,
    required this.onTapCross,
    required this.onTapPickCerti,
    required this.roles,
    this.isCertificateUploaded = false,
  });

  @override
  State<JobExperienceFillingCard> createState() => _JobExperienceFillingCardState();
}

class _JobExperienceFillingCardState extends State<JobExperienceFillingCard> {
  @override
  Widget build(BuildContext context) {
    developer.log("🧱 Rebuilding UserExperienceApprovalScreen UI");
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 4,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Company Name Row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    widget.company_name,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: widget.onTapCross,
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Job Role/Profile with Autocomplete
            const Text("Job Role/Profile", style: TextStyle(fontSize: 12)),
            Autocomplete<String>(
              optionsBuilder: (textEditingValue) {
                if (textEditingValue.text.isEmpty) return widget.roles;
                return widget.roles
                    .where((role) => role.toLowerCase().contains(textEditingValue.text.toLowerCase()));
              },
              onSelected: (selection) {
                widget.jobRoleController.text = selection;
              },
              fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  decoration: InputDecoration(
                    hintText: "Digital Marketing",
                    fillColor: Colors.white,
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                );
              },
            ),

            const SizedBox(height: 8),

            // Start & End Year
            Row(
              children: [
                Expanded(
                  child: DatePickerField(
                    controller: widget.start_year,
                    fillColor: Colors.white,
                    hintText: "Choose year",
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DatePickerField(
                    controller: widget.end_year,
                    fillColor: Colors.white,
                    hintText: "Choose year",
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // CTC
            const Text("CTC", style: TextStyle(fontSize: 12)),
            CustomTextField(
              controller: widget.currentCTC,
              hintText: "Eg. 4,00,000",
              fillColor: Colors.white,
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.isEmpty) return "Required";
                return null;
              },
            ),

            // Experience Certificate Upload
            const SizedBox(height: 8),
            GestureDetector(
              onTap: widget.onTapPickCerti,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      "assets/Icons/application_icon.svg",
                      color: widget.isCertificateUploaded ? Colors.green : Colors.grey,
                      height: 12,
                      width: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.experienceProofName ?? "Upload Certificate",
                      style: TextStyle(
                        fontSize: 10,
                        color: widget.isCertificateUploaded ? Colors.green : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class JobExperienceFillingCardData {
  final String company_name;
  String? expProof;
  final TextEditingController jobRoleController;
  final TextEditingController start_year;
  final TextEditingController end_year;
  final TextEditingController currentCTC;

  JobExperienceFillingCardData({
    required this.company_name,
    this.expProof,
    required this.jobRoleController,
    required this.start_year,
    required this.end_year,
    required this.currentCTC,
  });
}